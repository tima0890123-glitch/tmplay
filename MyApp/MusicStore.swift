import AVFoundation
import Combine
import CoreMedia
import Foundation
import SwiftUI
import UIKit
import MediaPlayer

private struct ITunesArtworkSearch: Decodable {
    let results: [ITunesArtworkResult]
}

private struct ITunesArtworkResult: Decodable {
    let trackName: String?
    let artistName: String?
    let artworkUrl100: String?
}

enum TrackLinkImportError: LocalizedError {
    case invalidURL
    case httpsRequired
    case notDirectAudio
    case fileTooLarge
    case unableToReadAudio
    case unableToAdd
    case downloadFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL: "Enter a valid link."
        case .httpsRequired: "Use a secure HTTPS link to a public audio file."
        case .notDirectAudio: "This link doesn’t point directly to a supported audio file."
        case .fileTooLarge: "This audio file is larger than the 100 MB limit. MP3 files are not limited."
        case .unableToReadAudio: "tmplay downloaded the file, but this device can’t read its audio format."
        case .unableToAdd: "The audio downloaded, but tmplay couldn’t add it to the playlist."
        case .downloadFailed(let detail): "The audio link couldn’t be downloaded. \(detail)"
        }
    }
}

@MainActor
final class MusicStore: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var tracks: [MusicTrack] = []
    @Published private(set) var favoriteTrackIDs: Set<UUID> = []
    @Published private(set) var favoriteAlbumNames: Set<String> = []
    @Published private(set) var favoriteArtistNames: Set<String> = []
    @Published private(set) var favoritePlaylistIDs: Set<UUID> = []
    @Published private(set) var playlists: [MusicPlaylist] = []
    @Published private(set) var recentlyPlayedIDs: [UUID] = []
    @Published private(set) var currentTrackID: UUID?
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published var repeatMode: RepeatMode = .off
    @Published var isShuffleEnabled = false
    @Published var autoplayEnabled = true
    @Published private(set) var playbackRate: Float = 1
    @Published var errorMessage: String?
    @Published private(set) var importNotice: String?
    @Published private(set) var shouldShowNowPlaying = false

    private var audioPlayer: AVAudioPlayer?
    private var fallbackArtworkTrackID: UUID?
    private var fallbackArtworkImage: UIImage?
    @Published private(set) var queueIDs: [UUID] = []
    private var progressTask: Task<Void, Never>?
    private static let libraryKey = "tmplay.library.v1"

    private struct SavedLibrary: Codable {
        var tracks: [MusicTrack]
        var favoriteTrackIDs: Set<UUID>
        var favoriteAlbumNames: Set<String>
        var favoriteArtistNames: Set<String>
        var favoritePlaylistIDs: Set<UUID>
        var playlists: [MusicPlaylist]
        var recentlyPlayedIDs: [UUID]
        var currentTrackID: UUID?
        var repeatMode: RepeatMode
        var isShuffleEnabled: Bool
        var autoplayEnabled: Bool
        var playbackRate: Float
    }

    static var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static func fileURL(for fileName: String) -> URL {
        documentsDirectory.appendingPathComponent(fileName)
    }

    var queuedTracks: [MusicTrack] { queueIDs.compactMap(track(with:)) }

    var currentTrack: MusicTrack? {
        guard let currentTrackID else { return nil }
        return tracks.first { $0.id == currentTrackID }
    }

    var recentTracks: [MusicTrack] {
        recentlyPlayedIDs.compactMap(track(with:))
    }

    var albums: [String] {
        Array(Set(tracks.map(\.album))).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    var artists: [String] {
        Array(Set(tracks.map(\.artist))).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    override init() {
        super.init()
        configureRemoteCommands()
        guard let data = UserDefaults.standard.data(forKey: Self.libraryKey),
              let saved = try? JSONDecoder().decode(SavedLibrary.self, from: data) else { return }

        let existingTracks = saved.tracks.filter {
            // Keep saved song references even if they do not have a local file yet.
            $0.audioFileName.isEmpty || FileManager.default.fileExists(atPath: Self.fileURL(for: $0.audioFileName).path)
        }
        let validIDs = Set(existingTracks.map(\.id))
        tracks = existingTracks
        favoriteTrackIDs = saved.favoriteTrackIDs.intersection(validIDs)
        favoriteAlbumNames = saved.favoriteAlbumNames
        favoriteArtistNames = saved.favoriteArtistNames
        playlists = saved.playlists.map { playlist in
            var copy = playlist
            copy.trackIDs = copy.trackIDs.filter(validIDs.contains)
            return copy
        }
        favoritePlaylistIDs = saved.favoritePlaylistIDs.intersection(Set(playlists.map(\.id)))
        recentlyPlayedIDs = saved.recentlyPlayedIDs.filter(validIDs.contains)
        currentTrackID = saved.currentTrackID.flatMap { validIDs.contains($0) ? $0 : nil }
        queueIDs = existingTracks.map(\.id)
        repeatMode = saved.repeatMode
        isShuffleEnabled = saved.isShuffleEnabled
        autoplayEnabled = saved.autoplayEnabled
        playbackRate = saved.playbackRate
    }

    func track(with id: UUID) -> MusicTrack? {
        tracks.first { $0.id == id }
    }

    func tracks(in playlist: MusicPlaylist) -> [MusicTrack] {
        playlist.trackIDs.compactMap(track(with:))
    }

    func moveInLibrary(_ track: MusicTrack, relativeTo target: MusicTrack, after: Bool) {
        guard let sourceIndex = tracks.firstIndex(where: { $0.id == track.id }),
              tracks.contains(where: { $0.id == target.id }), sourceIndex != tracks.firstIndex(where: { $0.id == target.id }) else { return }
        var reordered = tracks
        reordered.remove(at: sourceIndex)
        let targetIndex = reordered.firstIndex(where: { $0.id == target.id }) ?? reordered.endIndex
        reordered.insert(track, at: min(targetIndex + (after ? 1 : 0), reordered.endIndex))
        tracks = reordered
        if queueIDs.count == tracks.count, Set(queueIDs) == Set(tracks.map(\.id)) {
            queueIDs = tracks.map(\.id)
        }
        saveLibrary()
    }

    func reorder(_ track: MusicTrack, in playlist: MusicPlaylist, relativeTo target: MusicTrack, after: Bool) {
        guard let playlistIndex = playlists.firstIndex(where: { $0.id == playlist.id }),
              let sourceIndex = playlists[playlistIndex].trackIDs.firstIndex(of: track.id),
              playlists[playlistIndex].trackIDs.contains(target.id), track.id != target.id else { return }
        var reordered = playlists[playlistIndex].trackIDs
        reordered.remove(at: sourceIndex)
        let targetIndex = reordered.firstIndex(of: target.id) ?? reordered.endIndex
        reordered.insert(track.id, at: min(targetIndex + (after ? 1 : 0), reordered.endIndex))
        playlists[playlistIndex].trackIDs = reordered
        saveLibrary()
    }

    func showImportNotice(_ count: Int) {
        importNotice = count == 1 ? "1 song was added to your library." : "\(count) songs were added to your library."
    }

    func clearImportNotice() { importNotice = nil }
    func requestNowPlayingPresentation() { shouldShowNowPlaying = true }
    func clearNowPlayingRequest() { shouldShowNowPlaying = false }

    func tracks(in album: String) -> [MusicTrack] {
        tracks.filter { $0.album == album }
    }

    func tracks(by artist: String) -> [MusicTrack] {
        tracks.filter { $0.artist == artist }
    }

    func isFavorite(_ track: MusicTrack) -> Bool {
        favoriteTrackIDs.contains(track.id)
    }

    func toggleFavorite(_ track: MusicTrack) {
        if favoriteTrackIDs.contains(track.id) {
            favoriteTrackIDs.remove(track.id)
        } else {
            favoriteTrackIDs.insert(track.id)
        }
        saveLibrary()
    }

    func toggleFavoriteAlbum(_ album: String) {
        if favoriteAlbumNames.contains(album) {
            favoriteAlbumNames.remove(album)
        } else {
            favoriteAlbumNames.insert(album)
        }
        saveLibrary()
    }

    func toggleFavoriteArtist(_ artist: String) {
        if favoriteArtistNames.contains(artist) {
            favoriteArtistNames.remove(artist)
        } else {
            favoriteArtistNames.insert(artist)
        }
        saveLibrary()
    }

    func isFavorite(_ playlist: MusicPlaylist) -> Bool {
        favoritePlaylistIDs.contains(playlist.id)
    }

    func toggleFavorite(_ playlist: MusicPlaylist) {
        if favoritePlaylistIDs.contains(playlist.id) {
            favoritePlaylistIDs.remove(playlist.id)
        } else {
            favoritePlaylistIDs.insert(playlist.id)
        }
        saveLibrary()
    }

    func importFiles(_ urls: [URL]) async -> Int {
        let manager = FileManager.default
        let audioFolder = Self.documentsDirectory.appendingPathComponent("Audio", isDirectory: true)
        let artFolder = Self.documentsDirectory.appendingPathComponent("Artwork", isDirectory: true)
        do {
            try manager.createDirectory(at: audioFolder, withIntermediateDirectories: true)
            try manager.createDirectory(at: artFolder, withIntermediateDirectories: true)
        } catch {
            errorMessage = "tmplay couldn’t prepare its music library. Please try again."
            return 0
        }

        var importedCount = 0
        var failures: [String] = []
        var artworkLookupIDs: [UUID] = []
        for sourceURL in urls {
            let accessed = sourceURL.startAccessingSecurityScopedResource()
            defer {
                if accessed { sourceURL.stopAccessingSecurityScopedResource() }
            }

            let fileExtension = sourceURL.pathExtension.isEmpty ? "audio" : sourceURL.pathExtension.lowercased()
            let destinationName = "\(UUID().uuidString).\(fileExtension)"
            let destinationURL = audioFolder.appendingPathComponent(destinationName)
            do {
                try manager.copyItem(at: sourceURL, to: destinationURL)
                let asset = AVURLAsset(url: destinationURL)
                let metadata = (try? await asset.load(.commonMetadata)) ?? []
                let titleFromTag: String?
                if let item = metadata.first(where: { $0.identifier == .commonIdentifierTitle }) { titleFromTag = try? await item.load(.stringValue) } else { titleFromTag = nil }
                let artistFromTag: String?
                if let item = metadata.first(where: { $0.identifier == .commonIdentifierArtist }) { artistFromTag = try? await item.load(.stringValue) } else { artistFromTag = nil }
                let albumFromTag: String?
                if let item = metadata.first(where: { $0.identifier == .commonIdentifierAlbumName }) { albumFromTag = try? await item.load(.stringValue) } else { albumFromTag = nil }
                let baseName = sourceURL.deletingPathExtension().lastPathComponent
                let nameParts = baseName.components(separatedBy: " - ")
                let inferredArtist = nameParts.count > 1 ? nameParts[0].trimmingCharacters(in: .whitespaces) : "Local audio"
                let inferredTitle = nameParts.count > 1 ? nameParts.dropFirst().joined(separator: " - ").trimmingCharacters(in: .whitespaces) : baseName

                var length: TimeInterval = 0
                if let loadedDuration = try? await asset.load(.duration) {
                    let seconds = CMTimeGetSeconds(loadedDuration)
                    if seconds.isFinite, seconds > 0 { length = seconds }
                }

                let rawArtworkData: Data?
                if let item = metadata.first(where: { $0.identifier == .commonIdentifierArtwork }) { rawArtworkData = try? await item.load(.dataValue) } else { rawArtworkData = nil }
                let normalizedArtworkData = rawArtworkData.flatMap { UIImage(data: $0)?.jpegData(compressionQuality: 0.9) }
                var artworkName: String?
                if let artwork = normalizedArtworkData {
                    let imageName = "\(UUID().uuidString).jpg"
                    do {
                        try artwork.write(to: artFolder.appendingPathComponent(imageName), options: .atomic)
                        artworkName = "Artwork/\(imageName)"
                    } catch {
                        artworkName = nil
                    }
                }

                let track = MusicTrack(
                    title: titleFromTag.flatMap { $0.isEmpty ? nil : $0 } ?? inferredTitle,
                    artist: artistFromTag.flatMap { $0.isEmpty ? nil : $0 } ?? inferredArtist,
                    album: albumFromTag.flatMap { $0.isEmpty ? nil : $0 } ?? "Single",
                    audioFileName: "Audio/\(destinationName)",
                    artworkFileName: artworkName,
                    duration: length,
                    paletteIndex: Self.paletteIndex(from: normalizedArtworkData, fallback: baseName)
                )
                tracks.insert(track, at: 0)
                if artworkName == nil { artworkLookupIDs.append(track.id) }
                importedCount += 1
            } catch {
                failures.append(sourceURL.lastPathComponent)
            }
        }

        if importedCount > 0 {
            saveLibrary()
            for trackID in artworkLookupIDs {
                Task { await self.fetchArtwork(for: trackID) }
            }
            if failures.isEmpty {
                errorMessage = nil
            } else {
                errorMessage = "Imported \(importedCount) file(s). Couldn’t import: \(failures.prefix(3).joined(separator: ", "))."
            }
        } else if !failures.isEmpty {
            errorMessage = "Couldn’t import those audio files. Check that they’re accessible and try again."
        }
        return importedCount
    }

    func addAudioLink(_ rawURL: String, to playlist: MusicPlaylist) async throws {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), let host = url.host, !host.isEmpty else {
            throw TrackLinkImportError.invalidURL
        }
        guard scheme == "https" else { throw TrackLinkImportError.httpsRequired }

        let (downloadURL, response): (URL, URLResponse)
        do {
            (downloadURL, response) = try await URLSession.shared.download(from: url)
        } catch {
            throw TrackLinkImportError.downloadFailed(error.localizedDescription)
        }
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw TrackLinkImportError.notDirectAudio
        }

        let fileManager = FileManager.default
        let mimeType = (httpResponse.mimeType ?? "").lowercased()
        let supportedExtensions: Set<String> = ["mp3", "m4a", "aac", "wav", "aif", "aiff", "caf", "flac"]
        let remoteName = url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent
        var fileExtension = URL(fileURLWithPath: remoteName).pathExtension.lowercased()
        if fileExtension.isEmpty {
            switch mimeType {
            case "audio/mpeg": fileExtension = "mp3"
            case "audio/mp4", "audio/x-m4a": fileExtension = "m4a"
            case "audio/aac": fileExtension = "aac"
            case "audio/wav", "audio/x-wav": fileExtension = "wav"
            case "audio/aiff", "audio/x-aiff": fileExtension = "aiff"
            case "audio/flac", "audio/x-flac": fileExtension = "flac"
            default: break
            }
        }
        let isAudioResponse = mimeType.hasPrefix("audio/")
        let isKnownAudioFile = supportedExtensions.contains(fileExtension)
        let isOpaqueAudioFile = ["application/octet-stream", "binary/octet-stream", ""].contains(mimeType) && isKnownAudioFile
        guard (isAudioResponse || isOpaqueAudioFile), isKnownAudioFile else {
            throw TrackLinkImportError.notDirectAudio
        }
        if fileExtension != "mp3" {
            let maximumBytes: Int64 = 100 * 1_024 * 1_024
            if httpResponse.expectedContentLength > maximumBytes {
                throw TrackLinkImportError.fileTooLarge
            }
            if let attributes = try? fileManager.attributesOfItem(atPath: downloadURL.path),
               let fileSize = attributes[.size] as? NSNumber,
               fileSize.int64Value > maximumBytes {
                throw TrackLinkImportError.fileTooLarge
            }
        }

        let remoteBaseName = URL(fileURLWithPath: remoteName).deletingPathExtension().lastPathComponent
        let safeBaseName = String(remoteBaseName.filter { $0.isLetter || $0.isNumber || " -_()".contains($0) }.prefix(100))
        let displayName = safeBaseName.isEmpty ? "Linked audio" : safeBaseName
        let incomingFolder = Self.documentsDirectory.appendingPathComponent("Audio/Incoming", isDirectory: true)
        try fileManager.createDirectory(at: incomingFolder, withIntermediateDirectories: true)
        let stagingURL = incomingFolder.appendingPathComponent("\(displayName).\(fileExtension)")
        try? fileManager.removeItem(at: stagingURL)
        defer { try? fileManager.removeItem(at: stagingURL) }

        do {
            try fileManager.copyItem(at: downloadURL, to: stagingURL)
            let validationPlayer = try AVAudioPlayer(contentsOf: stagingURL)
            guard validationPlayer.duration.isFinite, validationPlayer.duration > 0 else {
                throw TrackLinkImportError.unableToReadAudio
            }
        } catch let error as TrackLinkImportError {
            throw error
        } catch {
            throw TrackLinkImportError.unableToReadAudio
        }

        let importedCount = await importFiles([stagingURL])
        guard importedCount > 0, let importedTrack = tracks.first else {
            throw TrackLinkImportError.unableToAdd
        }
        add(importedTrack, to: playlist)
    }

    func play(_ track: MusicTrack, from collection: [MusicTrack]? = nil) {
        if let collection, !collection.isEmpty {
            queueIDs = collection.map(\.id)
        } else if !queueIDs.contains(track.id) {
            queueIDs = tracks.map(\.id)
        }
        guard queueIDs.contains(track.id) else { queueIDs.insert(track.id, at: 0); return playCurrent(track) }
        currentTrackID = track.id
        playCurrent(track)
    }

    func playAll(_ collection: [MusicTrack], shuffled: Bool = false) {
        guard !collection.isEmpty else { return }
        queueIDs = collection.map(\.id)
        isShuffleEnabled = shuffled
        let firstTrack = shuffled ? collection.randomElement()! : collection[0]
        currentTrackID = firstTrack.id
        playCurrent(firstTrack)
    }

    func togglePlayback() {
        guard let player = audioPlayer else {
            guard let currentTrack else {
                if let first = tracks.first { play(first, from: tracks) }
                return
            }
            play(currentTrack)
            return
        }
        if player.isPlaying {
            player.pause()
            isPlaying = false
            progressTask?.cancel()
            updateNowPlayingInfo()
        } else {
            if player.play() {
                isPlaying = true
                startProgressUpdates()
                updateNowPlayingInfo()
            } else {
                errorMessage = "This audio file can’t be played on this device."
            }
        }
    }

    func next() {
        advanceTrack(manual: true)
    }

    func previous() {
        guard let player = audioPlayer, let currentTrackID else { return }
        if player.currentTime > 3 {
            seek(to: 0)
            return
        }
        guard let index = queueIDs.firstIndex(of: currentTrackID), index > 0,
              let previousTrack = track(with: queueIDs[index - 1]) else {
            seek(to: 0)
            return
        }
        self.currentTrackID = previousTrack.id
        playCurrent(previousTrack)
    }

    func seek(to seconds: TimeInterval) {
        guard let player = audioPlayer else { return }
        player.currentTime = min(max(0, seconds), player.duration)
        currentTime = player.currentTime
        updateNowPlayingInfo()
    }

    func setRepeatMode(_ mode: RepeatMode) {
        repeatMode = mode
        saveLibrary()
    }

    func toggleShuffle() {
        isShuffleEnabled.toggle()
        saveLibrary()
    }

    func setAutoplayEnabled(_ enabled: Bool) {
        autoplayEnabled = enabled
        saveLibrary()
    }

    func setPlaybackRate(_ rate: Float) {
        playbackRate = min(max(rate, 0.5), 2.0)
        if let audioPlayer {
            audioPlayer.enableRate = true
            audioPlayer.rate = playbackRate
        }
        updateNowPlayingInfo()
        saveLibrary()
    }

    func enqueue(_ track: MusicTrack) {
        if !queueIDs.contains(track.id) { queueIDs.append(track.id) }
    }

    func removeFromQueue(_ track: MusicTrack) {
        guard currentTrackID != track.id else { return }
        queueIDs.removeAll { $0 == track.id }
    }

    func createPlaylist(named name: String) -> MusicPlaylist? {
        let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedName.isEmpty else { return nil }
        let playlist = MusicPlaylist(name: cleanedName)
        playlists.insert(playlist, at: 0)
        saveLibrary()
        return playlist
    }

    func renamePlaylist(_ playlist: MusicPlaylist, to name: String) {
        let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedName.isEmpty, let index = playlists.firstIndex(where: { $0.id == playlist.id }) else { return }
        playlists[index].name = cleanedName
        saveLibrary()
    }

    func deletePlaylist(_ playlist: MusicPlaylist) {
        playlists.removeAll { $0.id == playlist.id }
        favoritePlaylistIDs.remove(playlist.id)
        saveLibrary()
    }

    func add(_ track: MusicTrack, to playlist: MusicPlaylist) {
        guard let index = playlists.firstIndex(where: { $0.id == playlist.id }), !playlists[index].trackIDs.contains(track.id) else { return }
        playlists[index].trackIDs.append(track.id)
        saveLibrary()
    }

    func remove(_ track: MusicTrack, from playlist: MusicPlaylist) {
        guard let index = playlists.firstIndex(where: { $0.id == playlist.id }) else { return }
        playlists[index].trackIDs.removeAll { $0 == track.id }
        saveLibrary()
    }

    func deleteTrack(_ track: MusicTrack) {
        if currentTrackID == track.id {
            audioPlayer?.stop()
            audioPlayer = nil
            isPlaying = false
            currentTrackID = nil
            currentTime = 0
            duration = 0
            progressTask?.cancel()
        }
        tracks.removeAll { $0.id == track.id }
        favoriteTrackIDs.remove(track.id)
        recentlyPlayedIDs.removeAll { $0 == track.id }
        queueIDs.removeAll { $0 == track.id }
        for index in playlists.indices {
            playlists[index].trackIDs.removeAll { $0 == track.id }
        }
        try? FileManager.default.removeItem(at: Self.fileURL(for: track.audioFileName))
        if let artworkFileName = track.artworkFileName {
            try? FileManager.default.removeItem(at: Self.fileURL(for: artworkFileName))
        }
        saveLibrary()
    }

    func clearRecentHistory() {
        recentlyPlayedIDs.removeAll()
        saveLibrary()
    }

    func clearError() {
        errorMessage = nil
    }

    private func fetchArtwork(for trackID: UUID) async {
        guard let track = track(with: trackID), track.artworkFileName == nil,
              !Self.normalized(track.title).isEmpty else { return }
        var components = URLComponents(string: "https://itunes.apple.com/search")
        components?.queryItems = [
            URLQueryItem(name: "term", value: "\(track.title) \(track.artist)"),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "8")
        ]
        guard let url = components?.url,
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let payload = try? JSONDecoder().decode(ITunesArtworkSearch.self, from: data),
              let match = Self.bestArtworkMatch(in: payload.results, title: track.title, artist: track.artist),
              let artworkString = match.artworkUrl100,
              let artworkURL = URL(string: artworkString.replacingOccurrences(of: "100x100bb", with: "600x600bb")),
              let (imageData, imageResponse) = try? await URLSession.shared.data(from: artworkURL),
              (imageResponse as? HTTPURLResponse)?.statusCode == 200,
              let image = UIImage(data: imageData),
              let jpeg = image.jpegData(compressionQuality: 0.9) else { return }

        let artFolder = Self.documentsDirectory.appendingPathComponent("Artwork", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: artFolder, withIntermediateDirectories: true)
            let imageName = "\(UUID().uuidString).jpg"
            try jpeg.write(to: artFolder.appendingPathComponent(imageName), options: .atomic)
            guard let index = tracks.firstIndex(where: { $0.id == trackID }) else { return }
            tracks[index].artworkFileName = "Artwork/\(imageName)"
            tracks[index].paletteIndex = Self.paletteIndex(from: jpeg, fallback: track.title + track.artist)
            saveLibrary()
            if currentTrackID == trackID {
                updateNowPlayingInfo()
            }
        } catch {
            return
        }
    }

    private static func normalized(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .filter { $0.isLetter || $0.isNumber }
    }

    private static func bestArtworkMatch(
        in results: [ITunesArtworkResult],
        title: String,
        artist: String
    ) -> ITunesArtworkResult? {
        let wantedTitle = normalized(title)
        let wantedArtist = normalized(artist)
        let artistParts = artist
            .replacingOccurrences(of: " featuring ", with: ",", options: .caseInsensitive)
            .replacingOccurrences(of: " feat. ", with: ",", options: .caseInsensitive)
            .replacingOccurrences(of: " feat ", with: ",", options: .caseInsensitive)
            .replacingOccurrences(of: " ft. ", with: ",", options: .caseInsensitive)
            .replacingOccurrences(of: " & ", with: ",", options: .caseInsensitive)
            .components(separatedBy: ",")
            .map(normalized)
            .filter { !$0.isEmpty && $0 != "localaudio" }

        return results.compactMap { result -> (ITunesArtworkResult, Int)? in
            guard let resultTitle = result.trackName.map(normalized),
                  let resultArtist = result.artistName.map(normalized) else { return nil }
            let titleScore: Int
            if resultTitle == wantedTitle { titleScore = 100 }
            else if resultTitle.hasPrefix(wantedTitle) || wantedTitle.hasPrefix(resultTitle) { titleScore = 70 }
            else { return nil }

            let artistMatches = wantedArtist == "localaudio"
                || resultArtist == wantedArtist
                || resultArtist.contains(wantedArtist)
                || wantedArtist.contains(resultArtist)
                || artistParts.contains(where: { resultArtist.contains($0) || $0.contains(resultArtist) })
            guard artistMatches else { return nil }
            return (result, titleScore + (resultArtist == wantedArtist ? 30 : 10))
        }
        .max(by: { $0.1 < $1.1 })?
        .0
    }

    private static func paletteIndex(from artworkData: Data?, fallback: String) -> Int {
        guard let artworkData, let image = UIImage(data: artworkData)?.cgImage else {
            let hash = fallback.hashValue % ArtworkPalette.all.count
            return (hash + ArtworkPalette.all.count) % ArtworkPalette.all.count
        }
        var pixel = [UInt8](repeating: 0, count: 4)
        pixel.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: 1,
                height: 1,
                bitsPerComponent: 8,
                bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
            ) else { return }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        let sampled = UIColor(red: CGFloat(pixel[0]) / 255, green: CGFloat(pixel[1]) / 255, blue: CGFloat(pixel[2]) / 255, alpha: 1)
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        sampled.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: nil)
        let swatches: [UIColor] = [
            UIColor(red: 0x67 / 255, green: 0x50 / 255, blue: 0xA4 / 255, alpha: 1),
            UIColor(red: 0x17 / 255, green: 0x6B / 255, blue: 0x68 / 255, alpha: 1),
            UIColor(red: 0xA4 / 255, green: 0x42 / 255, blue: 0x52 / 255, alpha: 1),
            UIColor(red: 0x31 / 255, green: 0x5D / 255, blue: 0xA8 / 255, alpha: 1),
            UIColor(red: 0x46 / 255, green: 0x6B / 255, blue: 0x3B / 255, alpha: 1),
            UIColor(red: 0x84 / 255, green: 0x54 / 255, blue: 0x00 / 255, alpha: 1),
            UIColor(red: 0x72 / 255, green: 0x56 / 255, blue: 0x6F / 255, alpha: 1),
            UIColor(red: 0x49 / 255, green: 0x62 / 255, blue: 0x76 / 255, alpha: 1)
        ]
        return swatches.enumerated().min { left, right in
            func score(_ color: UIColor) -> CGFloat {
                var h: CGFloat = 0; var s: CGFloat = 0; var b: CGFloat = 0
                color.getHue(&h, saturation: &s, brightness: &b, alpha: nil)
                let rawHue = abs(hue - h)
                let hueDistance = min(rawHue, 1 - rawHue)
                return hueDistance + abs(saturation - s) * 0.35 + abs(brightness - b) * 0.18
            }
            return score(left.element) < score(right.element)
        }?.offset ?? 0
    }

    private func playCurrent(_ track: MusicTrack) {
        progressTask?.cancel()
        audioPlayer?.stop()
        audioPlayer = nil
        currentTime = 0

        // Locally imported audio always plays from the device.
        if !track.audioFileName.isEmpty {
            playLocalFile(track)
            return
        }

        isPlaying = false
        errorMessage = "“\(track.title)” has no audio file on this device. Import the song file to play it."
    }

    private func playLocalFile(_ track: MusicTrack) {
        let fileURL = Self.fileURL(for: track.audioFileName)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            errorMessage = "The audio file for “\(track.title)” is missing. Remove it from your library and import it again."
            isPlaying = false
            return
        }
        do {
            try startPlayback(fileURL: fileURL, track: track)
        } catch {
            isPlaying = false
            errorMessage = "Couldn’t play “\(track.title)”. Try another audio file format."
        }
    }

    private func startPlayback(fileURL: URL, track: MusicTrack) throws {
        progressTask?.cancel()
        audioPlayer?.stop()
        do {
            #if os(iOS)
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
            try AVAudioSession.sharedInstance().setActive(true)
            #endif
            let player = try AVAudioPlayer(contentsOf: fileURL)
            player.delegate = self
            player.enableRate = true
            player.rate = playbackRate
            player.prepareToPlay()
            audioPlayer = player
            duration = player.duration
            currentTime = 0
            guard player.play() else {
                isPlaying = false
                errorMessage = "This file format couldn’t be started by the audio player."
                return
            }
            isPlaying = true
            errorMessage = nil
            recentlyPlayedIDs.removeAll { $0 == track.id }
            recentlyPlayedIDs.insert(track.id, at: 0)
            recentlyPlayedIDs = Array(recentlyPlayedIDs.prefix(30))
            saveLibrary()
            updateNowPlayingInfo()
            startProgressUpdates()
        } catch {
            isPlaying = false
            throw error
        }
    }

    private func advanceTrack(manual: Bool) {
        guard !queueIDs.isEmpty else { return }
        if !manual, repeatMode == .one, let currentTrack {
            currentTrackID = currentTrack.id
            playCurrent(currentTrack)
            return
        }
        if isShuffleEnabled, queueIDs.count > 1 {
            let candidates = queueIDs.filter { $0 != currentTrackID }
            if let nextID = candidates.randomElement(), let nextTrack = track(with: nextID) {
                currentTrackID = nextID
                playCurrent(nextTrack)
                return
            }
        }
        guard let currentTrackID, let index = queueIDs.firstIndex(of: currentTrackID) else {
            if let first = queueIDs.first.flatMap(track(with:)) { self.currentTrackID = first.id; playCurrent(first) }
            return
        }
        let nextIndex = index + 1
        guard nextIndex < queueIDs.count else {
            if repeatMode == .all, let first = queueIDs.first.flatMap(track(with:)) {
                self.currentTrackID = first.id
                playCurrent(first)
            } else if manual, let first = queueIDs.first.flatMap(track(with:)) {
                self.currentTrackID = first.id
                playCurrent(first)
            } else {
                isPlaying = false
                currentTime = duration
                progressTask?.cancel()
            }
            return
        }
        guard let nextTrack = track(with: queueIDs[nextIndex]) else { return }
        self.currentTrackID = nextTrack.id
        playCurrent(nextTrack)
    }

    private func startProgressUpdates() {
        progressTask?.cancel()
        progressTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 250_000_000)
                guard !Task.isCancelled, let self else { return }
                if let player = self.audioPlayer, player.isPlaying {
                    self.currentTime = player.currentTime
                    self.duration = player.duration
                    self.updateNowPlayingInfo()
                }
            }
        }
    }

    private func saveLibrary() {
        let snapshot = SavedLibrary(
            tracks: tracks,
            favoriteTrackIDs: favoriteTrackIDs,
            favoriteAlbumNames: favoriteAlbumNames,
            favoriteArtistNames: favoriteArtistNames,
            favoritePlaylistIDs: favoritePlaylistIDs,
            playlists: playlists,
            recentlyPlayedIDs: recentlyPlayedIDs,
            currentTrackID: currentTrackID,
            repeatMode: repeatMode,
            isShuffleEnabled: isShuffleEnabled,
            autoplayEnabled: autoplayEnabled,
            playbackRate: playbackRate
        )
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        UserDefaults.standard.set(data, forKey: Self.libraryKey)
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        if autoplayEnabled {
            advanceTrack(manual: false)
        } else {
            isPlaying = false
            progressTask?.cancel()
            updateNowPlayingInfo()
        }
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        isPlaying = false
        progressTask?.cancel()
        updateNowPlayingInfo()
        errorMessage = "tmplay couldn’t decode this audio file. Try importing a different format."
    }

    private func configureRemoteCommands() {
        let commands = MPRemoteCommandCenter.shared()
        commands.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.resumePlayback() }
            return .success
        }
        commands.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.pausePlayback() }
            return .success
        }
        commands.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.next() }
            return .success
        }
        commands.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.previous() }
            return .success
        }
        commands.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor [weak self] in self?.seek(to: event.positionTime) }
            return .success
        }
        commands.changePlaybackRateCommand.supportedPlaybackRates = [0.5, 0.75, 1, 1.25, 1.5, 2]
        commands.changePlaybackRateCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackRateCommandEvent else { return .commandFailed }
            Task { @MainActor [weak self] in self?.setPlaybackRate(event.playbackRate) }
            return .success
        }
    }

    private func resumePlayback() {
        if !isPlaying { togglePlayback() }
    }

    private func pausePlayback() {
        if isPlaying { togglePlayback() }
    }

    private func updateNowPlayingInfo() {
        guard let track = currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? playbackRate : 0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: playbackRate
        ]
        let artworkImage: UIImage
        if let artworkFileName = track.artworkFileName,
           let localArtwork = UIImage(contentsOfFile: Self.fileURL(for: artworkFileName).path) {
            artworkImage = localArtwork
        } else if fallbackArtworkTrackID == track.id, let fallbackArtworkImage {
            artworkImage = fallbackArtworkImage
        } else {
            let generatedArtwork = Self.generatedNowPlayingArtwork(for: track)
            fallbackArtworkTrackID = track.id
            fallbackArtworkImage = generatedArtwork
            artworkImage = generatedArtwork
        }
        info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: artworkImage.size) { _ in artworkImage }
        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo = info
        center.playbackState = isPlaying ? .playing : .paused
    }

    private static func generatedNowPlayingArtwork(for track: MusicTrack) -> UIImage {
        let palette = ArtworkPalette.palette(for: track.paletteIndex)
        let size = CGSize(width: 240, height: 240)
        return UIGraphicsImageRenderer(size: size).image { rendererContext in
            let context = rendererContext.cgContext
            let colors = [UIColor(palette.soft).cgColor, UIColor(palette.accent).cgColor, UIColor(palette.deep).cgColor] as CFArray
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.55, 1])!
            context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            context.setFillColor(UIColor.white.withAlphaComponent(0.14).cgColor)
            context.fillEllipse(in: CGRect(x: 150, y: -35, width: 150, height: 150))
            context.fillEllipse(in: CGRect(x: -48, y: 145, width: 160, height: 160))
            let symbolConfiguration = UIImage.SymbolConfiguration(pointSize: 104, weight: .semibold)
            if let note = UIImage(systemName: "music.note", withConfiguration: symbolConfiguration)?.withTintColor(.white, renderingMode: .alwaysOriginal) {
                note.draw(in: CGRect(x: 72, y: 65, width: 96, height: 112))
            }
        }
    }
}
