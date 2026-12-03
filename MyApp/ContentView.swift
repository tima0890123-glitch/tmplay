import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: MusicStore
    @AppStorage("tmplay.appearance") private var appearanceRaw = SonicAppearance.system.rawValue
    @AppStorage("tmplay.accent") private var accentRaw = AccentOption.lilac.rawValue
    @AppStorage("tmplay.backgroundPalette") private var backgroundPaletteRaw = BackgroundPaletteOption.system.rawValue
    @AppStorage("tmplay.customBackgroundHex") private var customBackgroundHex = "FBF9FF"
    @State private var selectedTab: SonicTab = .home
    @State private var showingImporter = false
    @State private var showingPlayer = false
    @State private var showingCreatePlaylist = false
    @State private var selectedPlaylist: MusicPlaylist?

    private var accent: Color {
        (AccentOption(rawValue: accentRaw) ?? .lilac).color
    }

    private var preferredColorScheme: ColorScheme? {
        let palette = BackgroundPaletteOption(rawValue: backgroundPaletteRaw) ?? .system
        if palette == .custom {
            switch BackgroundPaletteOption.appearance(forCustomHex: customBackgroundHex) {
            case .system: return nil
            case .light: return .light
            case .dark: return .dark
            }
        }
        if let paletteAppearance = palette.appearance {
            switch paletteAppearance {
            case .system: return nil
            case .light: return .light
            case .dark: return .dark
            }
        }
        switch SonicAppearance(rawValue: appearanceRaw) ?? .system {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var body: some View {
        ZStack {
            Color.tmBackground.ignoresSafeArea()
            screen
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .environment(\.tmAccent, accent)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                TMMiniPlayer { showingPlayer = true }
                TMNavigationDock(selection: $selectedTab)
            }
            .background(Color.tmBackground.opacity(0.80))
        }
        .sheet(isPresented: $showingImporter) {
            TMAudioDocumentPicker { result in
                showingImporter = false
                handleImport(result)
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showingPlayer) {
            TMNowPlayingScreen()
                .environmentObject(store)
                .environment(\.tmAccent, accent)
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
                .presentationBackground(Color.tmBackground)
        }
        .sheet(isPresented: $showingCreatePlaylist) {
            TMPlaylistEditorSheet()
                .environmentObject(store)
                .environment(\.tmAccent, accent)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $selectedPlaylist) { playlist in
            TMPlaylistDetailScreen(playlist: playlist)
                .environmentObject(store)
                .environment(\.tmAccent, accent)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .alert(store.importNotice == nil ? "tmplay" : "Added to library", isPresented: Binding(
            get: { store.errorMessage != nil || store.importNotice != nil },
            set: { if !$0 { store.clearError(); store.clearImportNotice() } }
        )) {
            Button("OK") { store.clearError(); store.clearImportNotice() }
        } message: {
            Text(store.errorMessage ?? store.importNotice ?? "")
        }
        .onChange(of: store.shouldShowNowPlaying) { _, shouldShow in
            guard shouldShow else { return }
            showingPlayer = true
            store.clearNowPlayingRequest()
        }
        .preferredColorScheme(preferredColorScheme)
        .animation(.easeInOut(duration: 0.24), value: selectedTab)
    }

    @ViewBuilder
    private var screen: some View {
        switch selectedTab {
        case .home:
            TMHomeScreen(
                onImport: { showingImporter = true },
                onSearch: { selectedTab = .search },
                onCreatePlaylist: { showingCreatePlaylist = true },
                onOpenPlaylist: { selectedPlaylist = $0 }
            )
        case .search:
            TMSearchScreen(onOpenPlaylist: { selectedPlaylist = $0 }, onOpenSettings: { selectedTab = .settings })
        case .favourites:
            TMFavouritesScreen(onOpenPlaylist: { selectedPlaylist = $0 })
        case .library:
            TMLibraryScreen(
                onImport: { showingImporter = true },
                onCreatePlaylist: { showingCreatePlaylist = true },
                onOpenPlaylist: { selectedPlaylist = $0 }
            )
        case .settings:
            TMSettingsScreen(onImport: { showingImporter = true })
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard !urls.isEmpty else { return }
            Task {
                let count = await store.importFiles(urls)
                if count > 0 {
                    selectedTab = .library
                    store.showImportNotice(count)
                }
            }
        case .failure(let error):
            store.errorMessage = "The file picker couldn’t open. \(error.localizedDescription)"
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(MusicStore())
}
