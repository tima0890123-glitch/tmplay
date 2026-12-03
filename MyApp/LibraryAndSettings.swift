import SwiftUI

struct TMLibraryScreen: View {
    @EnvironmentObject private var store: MusicStore
    @Environment(\.tmAccent) private var accent
    @State private var category: LibraryCategory = .songs
    @State private var isReorderingSongs = false
    @State private var showingCreate = false
    @State private var editingPlaylist: MusicPlaylist?
    @State private var renameText = ""
    @State private var showingRename = false
    @State private var deletingPlaylist: MusicPlaylist?
    @State private var showingDeleteAlert = false
    let onImport: () -> Void
    let onCreatePlaylist: () -> Void
    let onOpenPlaylist: (MusicPlaylist) -> Void

    private var displayedTracks: [MusicTrack] {
        switch category {
        case .recent: return store.recentTracks
        case .songs, .downloaded: return store.tracks
        default: return []
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 21) {
                TMPageHeader(
                    title: "Library",
                    eyebrow: "Your music",
                    trailing: AnyView(headerAction)
                )
                categoryPicker
                categoryContent
            }
            .padding(.top, 3)
            .padding(.bottom, 30)
            .frame(maxWidth: 860, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .sheet(isPresented: $showingCreate) {
            TMPlaylistEditorSheet().environmentObject(store).environment(\.tmAccent, accent)
                .presentationDetents([.medium]).presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showingRename) {
            if let editingPlaylist {
                TMPlaylistEditorSheet(existing: editingPlaylist).environmentObject(store).environment(\.tmAccent, accent)
                    .presentationDetents([.medium]).presentationDragIndicator(.visible)
            }
        }
        .alert("Delete playlist?", isPresented: $showingDeleteAlert, presenting: deletingPlaylist) { playlist in
            Button("Delete", role: .destructive) { store.deletePlaylist(playlist) }
            Button("Cancel", role: .cancel) {}
        } message: { playlist in
            Text("“\(playlist.name)” will be removed from your library. The audio files will stay on this device.")
        }
    }

    @ViewBuilder private var headerAction: some View {
        if category == .playlists {
            Button { showingCreate = true } label: {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(accent, in: TMWavyCircleShape())
                    .overlay(TMWavyCircleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.2))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Create playlist")
        } else if category == .songs || category == .downloaded {
            HStack(spacing: 12) {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) { isReorderingSongs.toggle() }
                } label: {
                    Text(isReorderingSongs ? "Done" : "Reorder")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(accent)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isReorderingSongs ? "Finish reordering songs" : "Reorder songs")

                Button(action: onImport) {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 42, height: 42)
                        .background(accent, in: TMWavyCircleShape())
                        .overlay(TMWavyCircleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Import audio")
            }
        } else {
            EmptyView()
        }
    }

    private var categoryPicker: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(LibraryCategory.allCases) { item in
                    TMChip(title: item.rawValue, isSelected: category == item) {
                        category = item
                        if item != .songs && item != .downloaded { isReorderingSongs = false }
                    }
                }
            }
            .padding(.horizontal, 18)
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder private var categoryContent: some View {
        switch category {
        case .songs, .downloaded, .recent:
            if displayedTracks.isEmpty {
                TMEmptyState(
                    symbol: category == .recent ? "clock" : "music.note.list",
                    title: category == .recent ? "Nothing played yet" : "Your library is ready",
                    message: category == .recent ? "Play a song and it’ll show up here." : "Import legally accessible audio files to build your collection.",
                    actionTitle: category == .recent ? nil : "Import audio",
                    action: category == .recent ? nil : onImport
                )
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(category == .recent ? "Recently played" : "\(displayedTracks.count) songs")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.tmMuted)
                        Spacer()
                        Button {
                            store.playAll(displayedTracks, shuffled: false)
                        } label: {
                            Label("Play all", systemImage: "play.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(accent)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 22)
                    if isReorderingSongs && category != .recent {
                        Text("Drag the handles to set song order.")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.tmMuted)
                            .padding(.horizontal, 22)
                    }
                    ForEach(displayedTracks) { track in
                        HStack(spacing: 8) {
                            if isReorderingSongs && category != .recent {
                                Image(systemName: "line.3.horizontal")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(accent)
                                    .frame(width: 28, height: 58)
                                    .contentShape(Rectangle())
                                    .draggable(track.id.uuidString)
                                    .accessibilityLabel("Drag to reorder \(track.title)")
                            }
                            TMTrackRow(track: track)
                        }
                        .contentShape(Rectangle())
                        .dropDestination(for: String.self) { draggedIDs, location in
                            guard isReorderingSongs, category != .recent,
                                  let idString = draggedIDs.first,
                                  let draggedID = UUID(uuidString: idString),
                                  let draggedTrack = store.track(with: draggedID) else { return false }
                            withAnimation(.snappy(duration: 0.22)) {
                                store.moveInLibrary(draggedTrack, relativeTo: track, after: location.y > 34)
                            }
                            return true
                        }
                    }
                }
            }
        case .playlists:
            if store.playlists.isEmpty {
                TMEmptyState(symbol: "music.note.list", title: "A place for every mood", message: "Create playlists and add songs from your library.", actionTitle: "Create playlist", action: { showingCreate = true })
            } else {
                VStack(spacing: 10) {
                    ForEach(store.playlists) { playlist in
                        TMPlaylistCard(
                            playlist: playlist,
                            open: { onOpenPlaylist(playlist) },
                            rename: {
                                editingPlaylist = playlist
                                showingRename = true
                            },
                            delete: {
                                deletingPlaylist = playlist
                                showingDeleteAlert = true
                            }
                        )
                    }
                }
                .padding(.horizontal, 18)
            }
        case .albums:
            if store.albums.isEmpty {
                TMEmptyState(symbol: "square.stack", title: "No albums yet", message: "Album details from your imported audio appear here.", actionTitle: "Import audio", action: onImport)
            } else {
                VStack(spacing: 4) {
                    ForEach(store.albums, id: \.self) { album in
                        let songs = store.tracks(in: album)
                        TMGroupRow(title: album, subtitle: "\(songs.first?.artist ?? "") · \(songs.count) songs", track: songs.first, isFavorite: store.favoriteAlbumNames.contains(album), toggleFavorite: { store.toggleFavoriteAlbum(album) }) {
                            store.playAll(songs)
                        }
                    }
                }
            }
        case .artists:
            if store.artists.isEmpty {
                TMEmptyState(symbol: "person.2", title: "No artists yet", message: "Artist names from your files will be grouped here.", actionTitle: "Import audio", action: onImport)
            } else {
                VStack(spacing: 4) {
                    ForEach(store.artists, id: \.self) { artist in
                        let songs = store.tracks(by: artist)
                        TMGroupRow(title: artist, subtitle: "\(songs.count) songs", track: songs.first, symbol: "person.fill", isFavorite: store.favoriteArtistNames.contains(artist), toggleFavorite: { store.toggleFavoriteArtist(artist) }) {
                            store.playAll(songs)
                        }
                    }
                }
            }
        }
    }
}

struct TMFavouritesScreen: View {
    @EnvironmentObject private var store: MusicStore
    @Environment(\.tmAccent) private var accent
    @State private var category: FavouriteCategory = .songs
    @State private var query = ""
    let onOpenPlaylist: (MusicPlaylist) -> Void

    private var favouriteTracks: [MusicTrack] {
        var ids = store.favoriteTrackIDs
        for album in store.favoriteAlbumNames { ids.formUnion(store.tracks(in: album).map(\.id)) }
        for artist in store.favoriteArtistNames { ids.formUnion(store.tracks(by: artist).map(\.id)) }
        for playlist in store.playlists where store.favoritePlaylistIDs.contains(playlist.id) { ids.formUnion(playlist.trackIDs) }
        return store.tracks.filter { ids.contains($0.id) }
            .sorted { $0.addedAt > $1.addedAt }
            .filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) || $0.artist.localizedCaseInsensitiveContains(query) || $0.album.localizedCaseInsensitiveContains(query) }
    }

    private var favouriteAlbums: [String] {
        store.favoriteAlbumNames.sorted().filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }
    }

    private var favouriteArtists: [String] {
        store.favoriteArtistNames.sorted().filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }
    }

    private var favouritePlaylists: [MusicPlaylist] {
        store.playlists.filter { store.favoritePlaylistIDs.contains($0.id) }
            .filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                TMPageHeader(title: "Favourites", eyebrow: "The ones you love")
                playbackActions
                categoryPicker
                searchField
                categoryContent
            }
            .padding(.top, 3)
            .padding(.bottom, 30)
            .frame(maxWidth: 860, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }

    private var playbackActions: some View {
        HStack(spacing: 10) {
            Button { store.playAll(favouriteTracks) } label: {
                Label("Play all", systemImage: "play.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(accent, in: Capsule())
                    .overlay(TMWavyCapsuleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.2))
            }
            .buttonStyle(.plain)
            .disabled(favouriteTracks.isEmpty)
            .opacity(favouriteTracks.isEmpty ? 0.5 : 1)
            Button { store.playAll(favouriteTracks, shuffled: true) } label: {
                Label("Shuffle", systemImage: "shuffle")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(accent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(accent.opacity(0.10), in: Capsule())
                            .overlay(TMWavyCapsuleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.1))
            }
            .buttonStyle(.plain)
            .disabled(favouriteTracks.isEmpty)
            .opacity(favouriteTracks.isEmpty ? 0.5 : 1)
        }
        .padding(.horizontal, 18)
    }

    private var categoryPicker: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(FavouriteCategory.allCases) { item in
                    TMChip(title: item.rawValue, isSelected: category == item) { category = item }
                }
            }
            .padding(.horizontal, 18)
        }
        .scrollIndicators(.hidden)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(Color.tmMuted)
            TextField("Search favourites", text: $query)
                .font(.system(size: 14, weight: .medium))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.tmMuted) }
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 46)
        .background(Color.tmSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.tmSurfaceVariant.opacity(0.6), lineWidth: 1))
        .padding(.horizontal, 18)
    }

    @ViewBuilder private var categoryContent: some View {
        switch category {
        case .songs:
            if favouriteTracks.isEmpty {
                TMEmptyState(symbol: "heart", title: "Keep the good ones close", message: "Tap the heart on a song to add it here.")
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Recently added")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.tmMuted)
                        .padding(.horizontal, 22)
                    ForEach(favouriteTracks) { TMTrackRow(track: $0) }
                }
            }
        case .albums:
            if favouriteAlbums.isEmpty {
                TMEmptyState(symbol: "square.stack", title: "Favourite albums", message: "Save an album here from your library.")
            } else {
                VStack(spacing: 4) {
                    ForEach(favouriteAlbums, id: \.self) { album in
                        let songs = store.tracks(in: album)
                        TMGroupRow(title: album, subtitle: "Album · \(songs.count) songs", track: songs.first) {
                            store.playAll(songs)
                        }
                        .contextMenu {
                            Button("Remove from favourites", systemImage: "heart.slash") { store.toggleFavoriteAlbum(album) }
                        }
                    }
                }
            }
        case .artists:
            if favouriteArtists.isEmpty {
                TMEmptyState(symbol: "person.2", title: "Favourite artists", message: "Save artists here from your library.")
            } else {
                VStack(spacing: 4) {
                    ForEach(favouriteArtists, id: \.self) { artist in
                        let songs = store.tracks(by: artist)
                        TMGroupRow(title: artist, subtitle: "Artist · \(songs.count) songs", track: songs.first, symbol: "person.fill") {
                            store.playAll(songs)
                        }
                        .contextMenu {
                            Button("Remove from favourites", systemImage: "heart.slash") { store.toggleFavoriteArtist(artist) }
                        }
                    }
                }
            }
        case .playlists:
            if favouritePlaylists.isEmpty {
                TMEmptyState(symbol: "music.note.list", title: "Favourite playlists", message: "Tap a playlist’s heart to keep it close.")
            } else {
                VStack(spacing: 10) {
                    ForEach(favouritePlaylists) { playlist in
                        TMPlaylistCard(playlist: playlist, open: { onOpenPlaylist(playlist) })
                    }
                }
                .padding(.horizontal, 18)
            }
        }
    }
}

struct TMPlaylistEditorSheet: View {
    @EnvironmentObject private var store: MusicStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.tmAccent) private var accent
    @State private var name: String
    private let existing: MusicPlaylist?

    init(existing: MusicPlaylist? = nil) {
        self.existing = existing
        _name = State(initialValue: existing?.name ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(existing == nil ? "New playlist" : "Rename playlist")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.tmOnSurface)
                    Text(existing == nil ? "Give this collection a name." : "Choose a name that feels right.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.tmMuted)
                }
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.tmMuted)
                        .frame(width: 34, height: 34)
                        .background(Color.tmSurfaceVariant, in: TMWavyCircleShape())
                        .overlay(TMWavyCircleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.15))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }
            TextField("Playlist name", text: $name)
                .font(.system(size: 16, weight: .medium))
                .padding(15)
                .background(Color.tmSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.tmSurfaceVariant, lineWidth: 1))
                .submitLabel(.done)
                .onSubmit(save)
            Button(action: save) {
                Text(existing == nil ? "Create playlist" : "Save changes")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(accent, in: Capsule())
                    .overlay(TMWavyCapsuleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.2))
            }
            .buttonStyle(.plain)
            .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .opacity(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1)
            Spacer(minLength: 0)
        }
        .padding(23)
        .background(Color.tmBackground.ignoresSafeArea())
    }

    private func save() {
        if let existing {
            store.renamePlaylist(existing, to: name)
        } else {
            _ = store.createPlaylist(named: name)
        }
        dismiss()
    }
}

struct TMPlaylistDetailScreen: View {
    @EnvironmentObject private var store: MusicStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.tmAccent) private var accent
    let playlist: MusicPlaylist
    @State private var showingAddSongs = false
    @State private var showingLinkImport = false
    @State private var isReorderingSongs = false
    @State private var showingRename = false
    @State private var showingDeleteAlert = false

    private var currentPlaylist: MusicPlaylist {
        store.playlists.first(where: { $0.id == playlist.id }) ?? playlist
    }

    private var songs: [MusicTrack] {
        store.tracks(in: currentPlaylist)
    }

    private var availableSongs: [MusicTrack] {
        store.tracks.filter { !currentPlaylist.trackIDs.contains($0.id) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                playlistHero
                HStack(spacing: 10) {
                    Button { store.playAll(songs) } label: {
                        Label("Play all", systemImage: "play.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(accent, in: Capsule())
                            .overlay(TMWavyCapsuleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.2))
                    }
                    .buttonStyle(.plain)
                    .disabled(songs.isEmpty)
                    .opacity(songs.isEmpty ? 0.5 : 1)
                    Button { store.playAll(songs, shuffled: true) } label: {
                        Label("Shuffle", systemImage: "shuffle")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(accent)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(accent.opacity(0.10), in: Capsule())
                            .overlay(TMWavyCapsuleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.1))
                    }
                    .buttonStyle(.plain)
                    .disabled(songs.isEmpty)
                    .opacity(songs.isEmpty ? 0.5 : 1)
                }
                .padding(.horizontal, 18)

                HStack {
                    Text("Songs · \(songs.count)")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.tmOnSurface)
                    Spacer()
                    HStack(spacing: 12) {
                        if songs.count > 1 {
                            Button {
                                withAnimation(.easeInOut(duration: 0.18)) { isReorderingSongs.toggle() }
                            } label: {
                                Text(isReorderingSongs ? "Done" : "Reorder")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(accent)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(isReorderingSongs ? "Finish reordering playlist" : "Reorder playlist songs")
                        }
                            Button { showingAddSongs.toggle() } label: {
                            Label(showingAddSongs ? "Done" : "Add songs", systemImage: showingAddSongs ? "checkmark" : "plus")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(accent)
                        }
                        .buttonStyle(.plain)
                        .disabled(availableSongs.isEmpty && !showingAddSongs)
                        Button { showingLinkImport = true } label: {
                            Label("From link", systemImage: "link")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(accent)
                        }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 22)

                if showingAddSongs {
                    if availableSongs.isEmpty {
                        Text("Every song in your library is already in this playlist.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color.tmMuted)
                            .padding(.horizontal, 22)
                    } else {
                        VStack(spacing: 4) {
                            ForEach(availableSongs) { track in
                                HStack(spacing: 12) {
                                    TMArtwork(track: track, cornerRadius: 12).frame(width: 46, height: 46)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(track.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.tmOnSurface).lineLimit(1)
                                        Text(track.artist).font(.system(size: 12, weight: .medium)).foregroundStyle(Color.tmMuted).lineLimit(1)
                                    }
                                    Spacer()
                                    Button { store.add(track, to: currentPlaylist) } label: {
                                        Image(systemName: "plus.circle.fill").font(.system(size: 22)).foregroundStyle(accent)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Add \(track.title)")
                                }
                                .padding(.horizontal, 22)
                                .padding(.vertical, 5)
                            }
                        }
                    }
                }

                if songs.isEmpty && !showingAddSongs {
                    TMEmptyState(symbol: "music.note.list", title: "This playlist is waiting", message: "Add songs from your library or from a direct audio link.", actionTitle: availableSongs.isEmpty ? nil : "Add songs", action: { showingAddSongs = true })
                } else if !songs.isEmpty {
                    VStack(spacing: 4) {
                        if isReorderingSongs {
                            Text("Drag the handles to set playlist order.")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Color.tmMuted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 22)
                                .padding(.bottom, 4)
                        }
                        ForEach(songs) { track in
                            HStack(spacing: 11) {
                                if isReorderingSongs {
                                    Image(systemName: "line.3.horizontal")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(accent)
                                        .frame(width: 24, height: 50)
                                        .contentShape(Rectangle())
                                        .draggable(track.id.uuidString)
                                        .accessibilityLabel("Drag to reorder \(track.title)")
                                }
                                Button { store.play(track, from: songs) } label: {
                                    HStack(spacing: 11) {
                                        TMArtwork(track: track, cornerRadius: 12).frame(width: 48, height: 48)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(track.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.tmOnSurface).lineLimit(1)
                                            Text(track.artist).font(.system(size: 12, weight: .medium)).foregroundStyle(Color.tmMuted).lineLimit(1)
                                        }
                                        Spacer(minLength: 2)
                                    }
                                }
                                .buttonStyle(.plain)
                                Menu {
                                    Button("Remove from playlist", systemImage: "minus.circle", role: .destructive) {
                                        store.remove(track, from: currentPlaylist)
                                    }
                                } label: {
                                    Image(systemName: "ellipsis")
                                        .font(.system(size: 17, weight: .medium))
                                        .foregroundStyle(Color.tmMuted)
                                        .frame(width: 38, height: 42)
                                }
                                .accessibilityLabel("Reorder or remove \(track.title)")
                            }
                            .padding(.horizontal, 22)
                            .padding(.vertical, 5)
                            .contentShape(Rectangle())
                            .dropDestination(for: String.self) { draggedIDs, location in
                                guard isReorderingSongs,
                                      let idString = draggedIDs.first,
                                      let draggedID = UUID(uuidString: idString),
                                      let draggedTrack = store.track(with: draggedID) else { return false }
                                withAnimation(.snappy(duration: 0.22)) {
                                    store.reorder(draggedTrack, in: currentPlaylist, relativeTo: track, after: location.y > 29)
                                }
                                return true
                            }
                        }
                    }
                }
            }
            .padding(.top, 7)
            .padding(.bottom, 28)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(Color.tmBackground)
        .scrollIndicators(.hidden)
        .sheet(isPresented: $showingRename) {
            TMPlaylistEditorSheet(existing: currentPlaylist)
                .environmentObject(store)
                .environment(\.tmAccent, accent)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showingLinkImport) {
            TMAddTrackFromLinkSheet(playlist: currentPlaylist)
                .environmentObject(store)
                .environment(\.tmAccent, accent)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .alert("Delete playlist?", isPresented: $showingDeleteAlert) {
            Button("Delete", role: .destructive) { store.deletePlaylist(currentPlaylist); dismiss() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("“\(currentPlaylist.name)” will be removed. The songs will remain in your library.")
        }
    }

    private var header: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.tmOnSurface)
                    .frame(width: 40, height: 40)
                    .background(Color.tmSurfaceVariant, in: TMWavyCircleShape())
                        .overlay(TMWavyCircleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.15))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close playlist")
            Spacer()
            Text("PLAYLIST")
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .tracking(1.5)
                .foregroundStyle(Color.tmMuted)
            Spacer()
            Menu {
                Button("Rename", systemImage: "pencil") { showingRename = true }
                Button("Delete", systemImage: "trash", role: .destructive) { showingDeleteAlert = true }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.tmOnSurface)
                    .frame(width: 40, height: 40)
                    .background(Color.tmSurfaceVariant, in: TMWavyCircleShape())
                        .overlay(TMWavyCircleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.15))
            }
            .accessibilityLabel("Playlist options")
        }
        .padding(.horizontal, 20)
    }

    private var playlistHero: some View {
        HStack(spacing: 18) {
            TMPlaylistArtwork(playlist: currentPlaylist)
                .frame(width: 128, height: 128)
            VStack(alignment: .leading, spacing: 8) {
                Text(currentPlaylist.name)
                    .font(.system(size: 25, weight: .bold, design: .rounded))
                    .tracking(-0.5)
                    .foregroundStyle(Color.tmOnSurface)
                    .lineLimit(2)
                Text("\(songs.count) songs · On device")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.tmMuted)
                Button { store.toggleFavorite(currentPlaylist) } label: {
                    Label(store.isFavorite(currentPlaylist) ? "Saved" : "Save playlist", systemImage: store.isFavorite(currentPlaylist) ? "heart.fill" : "heart")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(accent)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 21)
        .padding(.top, 5)
    }
}

private struct TMAddTrackFromLinkSheet: View {
    @EnvironmentObject private var store: MusicStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.tmAccent) private var accent
    let playlist: MusicPlaylist
    @State private var link = ""
    @State private var isImporting = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Add from link")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.tmOnSurface)
                    Text("Add a direct audio file to “\(playlist.name)”.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.tmMuted)
                }
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.tmMuted)
                        .frame(width: 36, height: 36)
                        .background(Color.tmSurfaceVariant, in: TMWavyCircleShape())
                        .overlay(TMWavyCircleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.15))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }

            HStack(spacing: 11) {
                Image(systemName: "link")
                    .foregroundStyle(accent)
                TextField("https://example.com/song.mp3", text: $link)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(importTrack)
            }
            .font(.system(size: 14, weight: .medium))
            .padding(.horizontal, 15)
            .frame(height: 52)
            .background(Color.tmSurfaceContainerHigh, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(Color.tmOutlineVariant, lineWidth: 1))

            Text("Use a public HTTPS link that points directly to an audio file.")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(Color.tmMuted)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: importTrack) {
                HStack(spacing: 9) {
                    if isImporting { ProgressView().tint(.white) }
                    else { Image(systemName: "arrow.down.to.line") }
                    Text(isImporting ? "Importing audio…" : "Import and add to playlist")
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(accent, in: Capsule())
                    .overlay(TMWavyCapsuleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.2))
            }
            .buttonStyle(.plain)
            .disabled(link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isImporting)
            .opacity(link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1)
            Spacer(minLength: 0)
        }
        .padding(22)
        .background(Color.tmBackground.ignoresSafeArea())
        .alert("Couldn’t add this song", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func importTrack() {
        guard !isImporting else { return }
        isImporting = true
        Task {
            do {
                try await store.addAudioLink(link, to: playlist)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
            isImporting = false
        }
    }
}

struct TMSettingsScreen: View {
    @EnvironmentObject private var store: MusicStore
    @Environment(\.tmAccent) private var activeAccent
    @AppStorage("tmplay.appearance") private var appearanceRaw = SonicAppearance.system.rawValue
    @AppStorage("tmplay.accent") private var accentRaw = AccentOption.lilac.rawValue
    @AppStorage("tmplay.backgroundPalette") private var backgroundPaletteRaw = BackgroundPaletteOption.system.rawValue
    @AppStorage("tmplay.customBackgroundHex") private var customBackgroundHex = "FBF9FF"
    @AppStorage("tmplay.dynamicColors") private var dynamicColors = true
    @State private var showingClearHistory = false
    let onImport: () -> Void

    private var appearance: Binding<SonicAppearance> {
        Binding(
            get: { SonicAppearance(rawValue: appearanceRaw) ?? .system },
            set: { appearanceRaw = $0.rawValue }
        )
    }

    private var rate: Binding<Double> {
        Binding(get: { Double(store.playbackRate) }, set: { store.setPlaybackRate(Float($0)) })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 23) {
                TMPageHeader(title: "Settings", eyebrow: "Make it yours")
                appearanceSection
                backgroundSection
                accentSection
                playbackSection
                librarySection
                aboutSection
            }
            .padding(.top, 3)
            .padding(.bottom, 32)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .alert("Clear listening history?", isPresented: $showingClearHistory) {
            Button("Clear history", role: .destructive) { store.clearRecentHistory() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes recently played items from tmplay. Your songs and playlists stay on this device.")
        }
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            TMSectionHeader(title: "Appearance", subtitle: "Choose how tmplay looks")
            HStack(spacing: 8) {
                ForEach(SonicAppearance.allCases) { option in
                    let selected = appearance.wrappedValue == option
                    Button {
                        appearance.wrappedValue = option
                        backgroundPaletteRaw = BackgroundPaletteOption.system.rawValue
                    } label: {
                        VStack(spacing: 5) {
                            Image(systemName: appearanceSymbol(for: option))
                                .font(.system(size: 15, weight: .semibold))
                            Text(option.rawValue)
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(selected ? activeAccent : Color.tmMuted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 58)
                        .background(selected ? activeAccent.opacity(0.13) : Color.tmSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(selected ? activeAccent.opacity(0.42) : Color.tmOutlineVariant, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 18)
            settingToggle(title: "Use album colors", detail: "Let artwork tint the full-screen player", isOn: $dynamicColors)
        }
    }

    private var backgroundSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            TMSectionHeader(title: "Background color", subtitle: "Material 3 surface palettes")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 136), spacing: 9)], spacing: 9) {
                ForEach(BackgroundPaletteOption.allCases.filter { $0 != .custom }) { option in
                    let selected = backgroundPaletteRaw == option.rawValue
                    Button {
                        backgroundPaletteRaw = option.rawValue
                        if let appearance = option.appearance {
                            appearanceRaw = appearance.rawValue
                        }
                    } label: {
                        HStack(spacing: 9) {
                            Circle()
                                .fill(option.color)
                                .frame(width: 23, height: 23)
                                .overlay(Circle().strokeBorder(Color.tmOutlineVariant, lineWidth: 1))
                            Text(option.title)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(selected ? activeAccent : Color.tmOnSurface)
                            Spacer(minLength: 0)
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(activeAccent)
                            }
                        }
                        .padding(.horizontal, 11)
                        .frame(height: 48)
                        .background(selected ? activeAccent.opacity(0.12) : Color.tmSurface, in: Capsule())
                        .overlay(TMWavyCapsuleShape().stroke(selected ? activeAccent.opacity(0.5) : Color.tmOutlineVariant, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                ColorPicker(selection: customBackgroundBinding, supportsOpacity: false) {
                    HStack(spacing: 9) {
                        Circle()
                            .fill(customBackgroundColor)
                            .frame(width: 23, height: 23)
                            .overlay(Circle().strokeBorder(Color.tmOutlineVariant, lineWidth: 1))
                        Text("Custom")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(backgroundPaletteRaw == BackgroundPaletteOption.custom.rawValue ? activeAccent : Color.tmOnSurface)
                        Spacer(minLength: 0)
                        if backgroundPaletteRaw == BackgroundPaletteOption.custom.rawValue {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(activeAccent)
                        }
                    }
                    .padding(.horizontal, 11)
                    .frame(height: 48)
                    .background(backgroundPaletteRaw == BackgroundPaletteOption.custom.rawValue ? activeAccent.opacity(0.12) : Color.tmSurface, in: Capsule())
                    .overlay(TMWavyCapsuleShape().stroke(backgroundPaletteRaw == BackgroundPaletteOption.custom.rawValue ? activeAccent.opacity(0.5) : Color.tmOutlineVariant, lineWidth: 1))
                }
                .accessibilityLabel("Choose a custom background color")
                .onChange(of: customBackgroundHex) { _, _ in
                    backgroundPaletteRaw = BackgroundPaletteOption.custom.rawValue
                }
            }
            .padding(.horizontal, 18)
        }
    }

    private var customBackgroundColor: Color {
        Color(hex: UInt32(customBackgroundHex, radix: 16) ?? 0xFBF9FF)
    }

    private var customBackgroundBinding: Binding<Color> {
        Binding(
            get: { customBackgroundColor },
            set: { customBackgroundHex = $0.tmHexString ?? "FBF9FF" }
        )
    }

    private func appearanceSymbol(for option: SonicAppearance) -> String {
        switch option {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max.fill"
        case .dark: "moon.fill"
        }
    }

    private var accentSection: some View {
        VStack(alignment: .leading, spacing: 13) {
            TMSectionHeader(title: "Button color", subtitle: "Material 3 base color palette")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 94), spacing: 9)], spacing: 9) {
                ForEach(AccentOption.allCases) { option in
                    let selected = accentRaw == option.rawValue
                    Button { accentRaw = option.rawValue } label: {
                        HStack(spacing: 9) {
                            Circle()
                                .fill(option.swatchColor)
                                .frame(width: 18, height: 18)
                                .overlay(Circle().strokeBorder(.white.opacity(0.45), lineWidth: 1))
                            Text(option.title)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Color.tmOnSurface)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            if selected { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(option.color) }
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 43)
                        .background(selected ? option.color.opacity(0.13) : Color.tmSurface, in: Capsule())
                        .overlay(TMWavyCapsuleShape().stroke(selected ? option.color.opacity(0.55) : Color.tmOutlineVariant, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(option.title) accent color\(selected ? ", selected" : "")")
                }
            }
            .padding(.horizontal, 18)
        }
    }

    private var playbackSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            TMSectionHeader(title: "Playback", subtitle: "Controls for your local files")
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Playback speed")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.tmOnSurface)
                        Text("\(store.playbackRate, specifier: "%.2g")×")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.tmMuted)
                    }
                    Spacer()
                    Slider(value: rate, in: 0.5...2.0, step: 0.05)
                        .tint(activeAccent)
                        .frame(maxWidth: 160)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                Divider().overlay(Color.tmSurfaceVariant.opacity(0.55))
                settingToggle(title: "Continue to next song", detail: "Move through the current queue when a track ends", isOn: Binding(get: { store.autoplayEnabled }, set: { store.setAutoplayEnabled($0) }))
                Divider().overlay(Color.tmSurfaceVariant.opacity(0.55))
                HStack(spacing: 12) {
                    Image(systemName: "airplay.audio")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(activeAccent)
                        .frame(width: 30)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Audio output")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.tmOnSurface)
                        Text("Choose an AirPlay or Bluetooth route")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.tmMuted)
                    }
                    Spacer()
                    TMRoutePicker().frame(width: 38, height: 38)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
            }
            .background(Color.tmSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.tmSurfaceVariant.opacity(0.55), lineWidth: 1))
            .padding(.horizontal, 18)
        }
    }

    private var librarySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            TMSectionHeader(title: "Your library", subtitle: "Stored privately on this device")
            VStack(spacing: 0) {
                Button(action: onImport) {
                    settingRow(symbol: "plus", title: "Import audio", detail: "Add files from Files or iCloud Drive", tint: activeAccent)
                }
                .buttonStyle(.plain)
                Divider().overlay(Color.tmSurfaceVariant.opacity(0.55))
                Button { showingClearHistory = true } label: {
                    settingRow(symbol: "clock.arrow.circlepath", title: "Clear listening history", detail: "Remove recently played items", tint: Color.tmMuted)
                }
                .buttonStyle(.plain)
            }
            .background(Color.tmSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.tmSurfaceVariant.opacity(0.55), lineWidth: 1))
            .padding(.horizontal, 18)
        }
    }

    private var aboutSection: some View {
        HStack(spacing: 14) {
            TMLogoMark(size: 54)
            VStack(alignment: .leading, spacing: 4) {
                Text("tmplay")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color.tmOnSurface)
                Text("A calmer place for your music · Version 1.0")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.tmMuted)
            }
            Spacer()
            Text("iOS 18+")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(activeAccent)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(activeAccent.opacity(0.1), in: Capsule())
        }
        .padding(16)
        .background(Color.tmSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.tmSurfaceVariant.opacity(0.55), lineWidth: 1))
        .padding(.horizontal, 18)
    }

    private func settingToggle(title: String, detail: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 13) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.tmOnSurface)
                Text(detail).font(.system(size: 11, weight: .medium)).foregroundStyle(Color.tmMuted).lineLimit(2)
            }
            Spacer(minLength: 6)
            Toggle(title, isOn: isOn)
                .labelsHidden()
                .tint(activeAccent)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.tmSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, 18)
    }

    private func settingRow(symbol: String, title: String, detail: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 16, weight: .medium)).foregroundStyle(tint).frame(width: 30)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.tmOnSurface)
                Text(detail).font(.system(size: 11, weight: .medium)).foregroundStyle(Color.tmMuted)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.tmMuted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}

struct TMLogoMark: View {
    var size: CGFloat = 40

    var body: some View {
        Image("TmplayLogo")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.23, style: .continuous))
            .accessibilityLabel("tmplay logo")
    }
}
