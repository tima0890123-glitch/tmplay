import SwiftUI

struct TMHomeScreen: View {
    @EnvironmentObject private var store: MusicStore
    @Environment(\.tmAccent) private var accent
    let onImport: () -> Void
    let onSearch: () -> Void
    let onCreatePlaylist: () -> Void
    let onOpenPlaylist: (MusicPlaylist) -> Void

    private var latestTracks: [MusicTrack] {
        store.tracks.sorted { $0.addedAt > $1.addedAt }
    }

    private var madeForYou: [MusicTrack] {
        let likedArtistNames = Set(store.tracks.filter { store.favoriteTrackIDs.contains($0.id) }.map(\.artist))
        let recentIDs = Set(store.recentlyPlayedIDs.prefix(4))
        let picks = store.tracks.filter { track in
            !store.favoriteTrackIDs.contains(track.id)
                && (!recentIDs.contains(track.id) || store.favoriteTrackIDs.isEmpty)
                && (likedArtistNames.isEmpty || likedArtistNames.contains(track.artist))
        }
        return Array((picks.isEmpty ? latestTracks.filter { !store.favoriteTrackIDs.contains($0.id) } : picks).prefix(10))
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        if hour < 12 { return "Good morning" }
        if hour < 18 { return "Good afternoon" }
        return "Good evening"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                if store.tracks.isEmpty {
                    firstListenCard
                } else {
                    listeningCard
                    if !store.recentTracks.isEmpty {
                        trackCarousel(title: "Recently played", subtitle: "Pick up where you left off", tracks: store.recentTracks)
                    }
                    if !store.favoriteTrackIDs.isEmpty {
                        trackCarousel(
                            title: "Your favourites",
                            subtitle: "The songs you keep close",
                            tracks: store.tracks.filter { store.favoriteTrackIDs.contains($0.id) }.sorted { $0.addedAt > $1.addedAt }
                        )
                    }
                    if !madeForYou.isEmpty {
                        trackCarousel(title: "Made for you", subtitle: "Picked from your listening", tracks: madeForYou)
                    }
                    trackCarousel(title: "Recently added", subtitle: "Fresh from your library", tracks: Array(latestTracks.prefix(12)))
                    playlistSection
                    collectionSection
                }
            }
            .padding(.top, 6)
            .padding(.bottom, 26)
            .frame(maxWidth: 860, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 9) {
                TMLogoMark(size: 28)
                Text("tmplay")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .tracking(-0.2)
                    .foregroundStyle(Color.tmOnSurface)
                Spacer()
                Button(action: onSearch) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.tmOnSurface)
                        .frame(width: 42, height: 42)
                        .background(Color.tmSurface, in: TMWavyCircleShape())
                        .overlay(TMWavyCircleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Search your music")
                Button(action: onImport) {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 42, height: 42)
                        .background(accent, in: TMWavyCircleShape())
                        .overlay(TMWavyCircleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Import audio")
            }
            VStack(alignment: .leading, spacing: 7) {
                Text(greeting)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .tracking(-1.1)
                    .foregroundStyle(Color.tmOnSurface)
                Text(store.tracks.isEmpty ? "Your music, together in one place." : "A little room for what moves you.")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.tmMuted)
            }
        }
        .padding(.horizontal, 22)
    }

    private var firstListenCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("YOUR LIBRARY, YOUR WAY")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .tracking(1.05)
                        .foregroundStyle(accent)
                    Text("Bring your music home.")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .tracking(-0.5)
                        .foregroundStyle(Color.tmOnSurface)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                ZStack {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(accent.opacity(0.13))
                        .frame(width: 72, height: 72)
                    Image(systemName: "waveform")
                        .font(.system(size: 31, weight: .medium))
                        .foregroundStyle(accent)
                    Circle()
                        .fill(Color.tmSurfaceContainerHigh)
                        .frame(width: 22, height: 22)
                        .overlay(Image(systemName: "plus").font(.system(size: 10, weight: .bold)).foregroundStyle(accent))
                        .overlay(Circle().strokeBorder(Color.tmOutlineVariant, lineWidth: 1))
                        .offset(x: 31, y: 30)
                }
                .accessibilityHidden(true)
            }
            Text("Add music stored on this device. Your files stay in your library.")
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(Color.tmMuted)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onImport) {
                Label("Import audio", systemImage: "plus")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(accent, in: Capsule())
                    .overlay(TMWavyCapsuleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.2))
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .background(Color.tmSurfaceContainerHigh, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [accent.opacity(0.055), .clear], startPoint: .topLeading, endPoint: .bottomTrailing))
                .allowsHitTesting(false)
        }
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Color.tmOutlineVariant, lineWidth: 1))
        .padding(.horizontal, 18)
    }

    private var listeningCard: some View {
        let track = store.currentTrack ?? store.recentTracks.first ?? store.tracks.first!
        return Button {
            if store.currentTrack?.id == track.id { store.togglePlayback() }
            else { store.play(track, from: store.tracks) }
        } label: {
            HStack(spacing: 15) {
                TMArtwork(track: track, cornerRadius: 18)
                    .frame(width: 76, height: 76)
                VStack(alignment: .leading, spacing: 5) {
                    Text(store.currentTrack?.id == track.id ? "NOW PLAYING" : "PICK UP WHERE YOU LEFT OFF")
                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(accent)
                    Text(track.title)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.tmOnSurface)
                        .lineLimit(1)
                    Text(track.artist)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.tmMuted)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Image(systemName: store.isPlaying && store.currentTrack?.id == track.id ? "pause.fill" : "play.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(accent, in: TMWavyCircleShape())
                    .overlay(TMWavyCircleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.2))
            }
            .padding(14)
            .background(Color.tmSurface, in: RoundedRectangle(cornerRadius: 25, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 25, style: .continuous).strokeBorder(Color.tmSurfaceVariant.opacity(0.55), lineWidth: 1))
            .padding(.horizontal, 18)
        }
        .buttonStyle(.plain)
    }

    private func trackCarousel(title: String, subtitle: String, tracks: [MusicTrack]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            TMSectionHeader(title: title, subtitle: subtitle)
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(tracks) { track in TMTrackCard(track: track) }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 3)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var playlistSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            TMSectionHeader(
                title: "Your playlists",
                subtitle: store.playlists.isEmpty ? "A place for every mood" : "Made by you",
                actionTitle: "Create",
                action: onCreatePlaylist
            )
            if store.playlists.isEmpty {
                Button(action: onCreatePlaylist) {
                    HStack(spacing: 13) {
                        Image(systemName: "plus")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(accent)
                            .frame(width: 52, height: 52)
                            .background(accent.opacity(0.11), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Create your first playlist")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(Color.tmOnSurface)
                            Text("Gather songs into a collection")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Color.tmMuted)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.tmMuted)
                    }
                    .padding(15)
                    .background(Color.tmSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.tmSurfaceVariant.opacity(0.55), lineWidth: 1))
                    .padding(.horizontal, 18)
                }
                .buttonStyle(.plain)
            } else {
                VStack(spacing: 9) {
                    ForEach(store.playlists.prefix(3)) { playlist in
                        TMPlaylistCard(
                            playlist: playlist,
                            open: { onOpenPlaylist(playlist) }
                        )
                    }
                }
                .padding(.horizontal, 18)
            }
        }
    }

    private var collectionSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            TMSectionHeader(title: "Your collection", subtitle: "Albums and artists from your files")
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(store.albums.prefix(8), id: \.self) { album in
                        let albumTracks = store.tracks(in: album)
                        if let first = albumTracks.first {
                            TMCollectionCard(title: album, subtitle: first.artist, track: first, count: albumTracks.count) {
                                store.playAll(albumTracks)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            if !store.artists.isEmpty {
                VStack(alignment: .leading, spacing: 13) {
                    TMSectionHeader(title: "Artists", subtitle: "From your music tags")
                    ScrollView(.horizontal) {
                        HStack(spacing: 12) {
                            ForEach(store.artists.prefix(10), id: \.self) { artist in
                                let artistTracks = store.tracks(by: artist)
                                if let first = artistTracks.first {
                                    TMCollectionCard(title: artist, subtitle: "Artist", track: first, count: artistTracks.count) {
                                        store.playAll(artistTracks)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
    }
}

struct TMCollectionCard: View {
    let title: String
    let subtitle: String
    let track: MusicTrack?
    let count: Int
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 9) {
                TMArtwork(track: track, paletteIndex: Int(truncatingIfNeeded: title.hashValue), cornerRadius: 19)
                    .frame(width: 142, height: 142)
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.tmOnSurface)
                    .lineLimit(1)
                Text(count == 1 ? subtitle : "\(count) tracks")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.tmMuted)
                    .lineLimit(1)
            }
            .frame(width: 142, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct TMSearchScreen: View {
    @EnvironmentObject private var store: MusicStore
    @Environment(\.tmAccent) private var accent
    @AppStorage("tmplay.searchHistory") private var historyRaw = ""
    @State private var query = ""
    let onOpenPlaylist: (MusicPlaylist) -> Void
    let onOpenSettings: () -> Void

    private var history: [String] {
        historyRaw.split(separator: "\u{1F}").map(String.init).filter { !$0.isEmpty }
    }

    private var matchingTracks: [MusicTrack] {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }
        return store.tracks.filter {
            $0.title.localizedCaseInsensitiveContains(query)
                || $0.artist.localizedCaseInsensitiveContains(query)
                || $0.album.localizedCaseInsensitiveContains(query)
        }
    }

    private var matchingPlaylists: [MusicPlaylist] {
        guard !query.isEmpty else { return [] }
        return store.playlists.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    private var matchingArtists: [String] {
        guard !query.isEmpty else { return [] }
        return store.artists.filter { $0.localizedCaseInsensitiveContains(query) }
    }

    private var matchingAlbums: [String] {
        guard !query.isEmpty else { return [] }
        return store.albums.filter { $0.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                TMPageHeader(title: "Search", eyebrow: "Find your next listen")
                searchField
                if query.isEmpty {
                    recentSearches
                    suggestions
                } else {
                    results
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 28)
            .frame(maxWidth: 860, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }

    private var searchField: some View {
        HStack(spacing: 11) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(accent)
            TextField("Songs, artists, albums…", text: $query)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.tmOnSurface)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit(saveSearch)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.tmMuted.opacity(0.7))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 54)
        .background(Color.tmSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.tmSurfaceVariant.opacity(0.7), lineWidth: 1))
        .padding(.horizontal, 18)
    }

    @ViewBuilder
    private var recentSearches: some View {
        if !history.isEmpty {
            VStack(alignment: .leading, spacing: 13) {
                HStack {
                    Text("Recent searches")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.tmOnSurface)
                    Spacer()
                    Button("Clear") { historyRaw = "" }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(accent)
                        .buttonStyle(.plain)
                }
                .padding(.horizontal, 22)
                VStack(spacing: 2) {
                    ForEach(history.prefix(5), id: \.self) { item in
                        Button { query = item } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "clock.arrow.circlepath")
                                    .foregroundStyle(Color.tmMuted)
                                Text(item)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(Color.tmOnSurface)
                                Spacer()
                                Image(systemName: "arrow.up.left")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(Color.tmMuted)
                            }
                            .padding(.horizontal, 22)
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("In your library")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(Color.tmOnSurface)
                .padding(.horizontal, 22)
            HStack(spacing: 9) {
                if let track = store.tracks.first { suggestion("A song", symbol: "music.note", search: track.title) }
                if let artist = store.artists.first { suggestion("An artist", symbol: "person.2", search: artist) }
                if let playlist = store.playlists.first { suggestion("A playlist", symbol: "music.note.list", search: playlist.name) }
            }
            .padding(.horizontal, 18)
            VStack(alignment: .leading, spacing: 9) {
                Text("Local audio")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.tmOnSurface)
                Text(store.tracks.isEmpty ? "Import audio files to search your library." : "Searches songs, albums, artists, and playlists on this device.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.tmMuted)
                if !store.tracks.isEmpty {
                    Text("Streaming services stay in their official apps; their APIs are not enabled in this build.")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(Color.tmMuted)
                        .padding(.top, 2)
                    Button("Service setup") { onOpenSettings() }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(accent)
                        .buttonStyle(.plain)
                        .padding(.top, 2)
                }
            }
            .padding(17)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.tmSurface, in: RoundedRectangle(cornerRadius: 21, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 21, style: .continuous).strokeBorder(Color.tmSurfaceVariant.opacity(0.55), lineWidth: 1))
            .padding(.horizontal, 18)
        }
    }

    private func suggestion(_ title: String, symbol: String, search: String) -> some View {
        Button { query = search; saveSearch() } label: {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                Text(title)
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Color.tmOnSurface)
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .background(Color.tmSurfaceVariant.opacity(0.68), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var results: some View {
        let hasResults = !matchingTracks.isEmpty || !matchingArtists.isEmpty || !matchingAlbums.isEmpty || !matchingPlaylists.isEmpty
        if !hasResults {
            TMEmptyState(symbol: "waveform", title: "No matches yet", message: "Try another title, artist, album, or playlist name.")
        } else {
            VStack(alignment: .leading, spacing: 20) {
                if !matchingTracks.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        TMSectionHeader(title: "Songs", subtitle: "\(matchingTracks.count) on this device")
                        ForEach(matchingTracks) { TMTrackRow(track: $0) }
                    }
                }
                if !matchingArtists.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        TMSectionHeader(title: "Artists")
                        ForEach(matchingArtists, id: \.self) { artist in
                            let songs = store.tracks(by: artist)
                            TMGroupRow(title: artist, subtitle: "Artist · \(songs.count) songs", track: songs.first) {
                                store.playAll(songs)
                            }
                        }
                    }
                }
                if !matchingAlbums.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        TMSectionHeader(title: "Albums")
                        ForEach(matchingAlbums, id: \.self) { album in
                            let songs = store.tracks(in: album)
                            TMGroupRow(title: album, subtitle: "Album · \(songs.first?.artist ?? "")", track: songs.first) {
                                store.playAll(songs)
                            }
                        }
                    }
                }
                if !matchingPlaylists.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        TMSectionHeader(title: "Playlists")
                        ForEach(matchingPlaylists) { playlist in
                            TMPlaylistCard(playlist: playlist, open: { onOpenPlaylist(playlist) })
                                .padding(.horizontal, 18)
                        }
                    }
                }
            }
        }
    }

    private func saveSearch() {
        let clean = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        var values = history
        values.removeAll { $0.localizedCaseInsensitiveCompare(clean) == .orderedSame }
        values.insert(clean, at: 0)
        historyRaw = values.prefix(8).joined(separator: "\u{1F}")
    }
}

struct TMGroupRow: View {
    let title: String
    let subtitle: String
    let track: MusicTrack?
    var symbol: String = "music.note"
    var isFavorite: Bool? = nil
    var toggleFavorite: (() -> Void)? = nil
    var action: () -> Void
    @Environment(\.tmAccent) private var accent

    var body: some View {
        HStack(spacing: 13) {
            Button(action: action) {
                HStack(spacing: 13) {
                    ZStack {
                        TMArtwork(track: track, paletteIndex: Int(truncatingIfNeeded: title.hashValue), cornerRadius: 14)
                        if track == nil {
                            Image(systemName: symbol)
                                .font(.system(size: 17, weight: .medium))
                                .foregroundStyle(.white)
                        }
                    }
                    .frame(width: 54, height: 54)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.tmOnSurface)
                            .lineLimit(1)
                        Text(subtitle)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.tmMuted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if let isFavorite, let toggleFavorite {
                Button(action: toggleFavorite) {
                    Image(systemName: isFavorite ? "heart.fill" : "heart")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(isFavorite ? accent : Color.tmMuted)
                        .frame(width: 38, height: 42)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isFavorite ? "Remove from favourites" : "Add to favourites")
            } else {
                Image(systemName: "play.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.tmMuted)
                    .frame(width: 34, height: 40)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 5)
    }
}
