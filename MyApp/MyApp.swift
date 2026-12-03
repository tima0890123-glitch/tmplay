import SwiftUI

@main
struct TMPlayApp: App {
    @StateObject private var store = MusicStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .onOpenURL { url in
                    if url.scheme == "tmplay" && url.host == "now-playing" {
                        store.requestNowPlayingPresentation()
                    }
                }
        }
    }
}
