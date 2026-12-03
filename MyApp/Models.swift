import Foundation

struct MusicTrack: Identifiable, Codable, Hashable {
    var id: UUID
    var title: String
    var artist: String
    var album: String
    var audioFileName: String
    var artworkFileName: String?
    var duration: TimeInterval
    var addedAt: Date
    var paletteIndex: Int

    init(
        id: UUID = UUID(),
        title: String,
        artist: String,
        album: String = "Single",
        audioFileName: String,
        artworkFileName: String? = nil,
        duration: TimeInterval = 0,
        addedAt: Date = .now,
        paletteIndex: Int = Int.random(in: 0..<8)
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.album = album
        self.audioFileName = audioFileName
        self.artworkFileName = artworkFileName
        self.duration = duration
        self.addedAt = addedAt
        self.paletteIndex = paletteIndex
    }
}

struct MusicPlaylist: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var trackIDs: [UUID]
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        trackIDs: [UUID] = [],
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.trackIDs = trackIDs
        self.createdAt = createdAt
    }
}

enum SonicTab: String, CaseIterable, Identifiable {
    case home = "Home"
    case search = "Search"
    case favourites = "Favourites"
    case library = "Library"
    case settings = "Settings"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .home: "house.fill"
        case .search: "magnifyingglass"
        case .favourites: "heart.fill"
        case .library: "square.stack.fill"
        case .settings: "slider.horizontal.3"
        }
    }
}

enum SonicAppearance: String, CaseIterable, Identifiable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    var id: String { rawValue }
}

enum RepeatMode: String, CaseIterable, Codable {
    case off = "Off"
    case all = "All"
    case one = "One"

    var symbol: String {
        self == .one ? "repeat.1" : "repeat"
    }
}

enum FavouriteCategory: String, CaseIterable, Identifiable {
    case songs = "Songs"
    case albums = "Albums"
    case artists = "Artists"
    case playlists = "Playlists"

    var id: String { rawValue }
}

enum LibraryCategory: String, CaseIterable, Identifiable {
    case playlists = "Playlists"
    case albums = "Albums"
    case artists = "Artists"
    case songs = "Songs"
    case downloaded = "Downloaded"
    case recent = "Recent"

    var id: String { rawValue }
}
