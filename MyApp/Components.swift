import AVKit
import SwiftUI
import UIKit

struct TMPageHeader: View {
    let title: String
    var eyebrow: String? = nil
    var trailing: AnyView? = nil

    var body: some View {
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                if let eyebrow {
                    Text(eyebrow.uppercased())
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .tracking(1.3)
                        .foregroundStyle(Color.tmMuted)
                }
                Text(title)
                    .font(.system(size: 31, weight: .bold, design: .rounded))
                    .tracking(-0.7)
                    .foregroundStyle(Color.tmOnSurface)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 8)
            if let trailing { trailing }
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
        .padding(.bottom, 8)
    }
}

struct TMSectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    @Environment(\.tmAccent) private var accent

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .tracking(-0.3)
                    .foregroundStyle(Color.tmOnSurface)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.tmMuted)
                }
            }
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(accent)
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 22)
    }
}

struct TMArtwork: View {
    let track: MusicTrack?
    var paletteIndex: Int = 0
    var cornerRadius: CGFloat = 22
    @Environment(\.tmAccent) private var accent

    private var palette: ArtworkPalette {
        ArtworkPalette.palette(for: track?.paletteIndex ?? paletteIndex)
    }

    private var localArtwork: UIImage? {
        guard let name = track?.artworkFileName else { return nil }
        return UIImage(contentsOfFile: MusicStore.fileURL(for: name).path)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let localArtwork {
                    Image(uiImage: localArtwork)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                        .transition(.opacity)
                } else {
                    artComposition(in: proxy.size)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(.white.opacity(0.24), lineWidth: 1)
            }
            .shadow(color: palette.deep.opacity(0.20), radius: 16, x: 0, y: 8)
        }
        .aspectRatio(1, contentMode: .fit)
        .animation(.easeInOut(duration: 0.22), value: track?.artworkFileName)
        .accessibilityLabel(track.map { "Artwork for \($0.title)" } ?? "tmplay music artwork")
    }

    @ViewBuilder
    private func artComposition(in size: CGSize) -> some View {
        let side = min(size.width, size.height)
        ZStack {
            LinearGradient(
                colors: [palette.soft, palette.accent, palette.deep],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(.white.opacity(0.28))
                .frame(width: side * 0.75)
                .offset(x: side * 0.33, y: -side * 0.30)
                .blur(radius: side * 0.012)
            Circle()
                .fill(palette.deep.opacity(0.34))
                .frame(width: side * 0.73)
                .offset(x: -side * 0.34, y: side * 0.35)
            RoundedRectangle(cornerRadius: side * 0.13, style: .continuous)
                .fill(.white.opacity(0.82))
                .frame(width: side * 0.12, height: side * 0.43)
                .rotationEffect(.degrees(25))
                .offset(x: -side * 0.16, y: side * 0.02)
            RoundedRectangle(cornerRadius: side * 0.13, style: .continuous)
                .fill(.white.opacity(0.94))
                .frame(width: side * 0.12, height: side * 0.62)
                .rotationEffect(.degrees(25))
                .offset(x: side * 0.01, y: side * 0.01)
            RoundedRectangle(cornerRadius: side * 0.13, style: .continuous)
                .fill(.white.opacity(0.70))
                .frame(width: side * 0.12, height: side * 0.34)
                .rotationEffect(.degrees(25))
                .offset(x: side * 0.18, y: side * 0.04)
            Circle()
                .fill(palette.soft)
                .frame(width: side * 0.13)
                .overlay(Circle().stroke(palette.deep.opacity(0.22), lineWidth: 1))
                .offset(x: side * 0.32, y: side * 0.31)
        }
        .frame(width: size.width, height: size.height)
    }
}

struct TMTrackRow: View {
    @EnvironmentObject private var store: MusicStore
    let track: MusicTrack
    var detail: String? = nil
    @Environment(\.tmAccent) private var accent

    var body: some View {
        HStack(spacing: 13) {
            Button { store.play(track) } label: {
                HStack(spacing: 13) {
                    TMArtwork(track: track, cornerRadius: 13)
                        .frame(width: 54, height: 54)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(track.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.tmOnSurface)
                            .lineLimit(1)
                        Text(detail ?? "\(track.artist)  ·  On device")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.tmMuted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button { store.toggleFavorite(track) } label: {
                Image(systemName: store.isFavorite(track) ? "heart.fill" : "heart")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(store.isFavorite(track) ? accent : Color.tmMuted)
                    .frame(width: 38, height: 42)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(store.isFavorite(track) ? "Remove from favourites" : "Add to favourites")
            Menu {
                Button { store.enqueue(track) } label: { Label("Play next", systemImage: "text.line.first.and.arrowtriangle.forward") }
                if !store.playlists.isEmpty {
                    Menu("Add to playlist") {
                        ForEach(store.playlists) { playlist in
                            Button(playlist.name) { store.add(track, to: playlist) }
                        }
                    }
                }
                Button(role: .destructive) { store.deleteTrack(track) } label: { Label("Remove from library", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.tmMuted)
                    .frame(width: 34, height: 42)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("More options for \(track.title)")
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 6)
    }
}

struct TMTrackCard: View {
    @EnvironmentObject private var store: MusicStore
    let track: MusicTrack
    var width: CGFloat = 156

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { store.play(track) } label: {
                TMArtwork(track: track, cornerRadius: 20)
                    .frame(width: width, height: width)
            }
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.tmOnSurface)
                    .lineLimit(1)
                Text(track.artist)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.tmMuted)
                    .lineLimit(1)
            }
            .frame(width: width, alignment: .leading)
        }
        .frame(width: width, alignment: .leading)
    }
}

struct TMEmptyState: View {
    @Environment(\.tmAccent) private var accent
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 29, weight: .medium))
                .foregroundStyle(accent)
                .frame(width: 72, height: 72)
                .background(accent.opacity(0.11), in: Circle())
            Text(title)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(Color.tmOnSurface)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(Color.tmMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 300)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(accent, in: Capsule())
                    .padding(.top, 3)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 26)
        .padding(.vertical, 34)
    }
}

struct TMChip: View {
    let title: String
    let isSelected: Bool
    var action: () -> Void
    @Environment(\.tmAccent) private var accent

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isSelected ? accent : Color.tmOnSurface)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(isSelected ? accent.opacity(0.14) : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(isSelected ? accent.opacity(0.42) : Color.tmOutlineVariant, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct TMPlaylistArtwork: View {
    let playlist: MusicPlaylist
    @EnvironmentObject private var store: MusicStore

    var body: some View {
        let tracks = store.tracks(in: playlist)
        ZStack {
            if tracks.isEmpty {
                TMArtwork(track: nil, paletteIndex: Int(truncatingIfNeeded: playlist.id.hashValue), cornerRadius: 20)
            } else {
                VStack(spacing: 1) {
                    HStack(spacing: 1) {
                        TMArtwork(track: tracks[0], cornerRadius: 0)
                        if tracks.count > 1 { TMArtwork(track: tracks[1], cornerRadius: 0) }
                        else { Color.tmSurfaceVariant }
                    }
                    HStack(spacing: 1) {
                        if tracks.count > 2 { TMArtwork(track: tracks[2], cornerRadius: 0) }
                        else { Color.tmSurfaceVariant }
                        if tracks.count > 3 { TMArtwork(track: tracks[3], cornerRadius: 0) }
                        else { Color.tmSurfaceVariant }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(.white.opacity(0.24), lineWidth: 1)
                }
            }
        }
        .frame(width: 148, height: 148)
    }
}

struct TMPlaylistCard: View {
    @EnvironmentObject private var store: MusicStore
    let playlist: MusicPlaylist
    var open: () -> Void
    var rename: (() -> Void)? = nil
    var delete: (() -> Void)? = nil
    @Environment(\.tmAccent) private var accent

    var body: some View {
        HStack(spacing: 14) {
            Button(action: open) {
                HStack(spacing: 14) {
                    TMPlaylistArtwork(playlist: playlist)
                        .frame(width: 72, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                    VStack(alignment: .leading, spacing: 5) {
                        Text(playlist.name)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.tmOnSurface)
                            .lineLimit(1)
                        Text("\(store.tracks(in: playlist).count) songs")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.tmMuted)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button { store.toggleFavorite(playlist) } label: {
                Image(systemName: store.isFavorite(playlist) ? "heart.fill" : "heart")
                    .foregroundStyle(store.isFavorite(playlist) ? accent : Color.tmMuted)
                    .frame(width: 38, height: 42)
            }
            .buttonStyle(.plain)
            if let rename, let delete {
                Menu {
                    Button("Rename playlist", systemImage: "pencil", action: rename)
                    Button("Delete playlist", systemImage: "trash", role: .destructive, action: delete)
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(Color.tmMuted)
                        .frame(width: 28, height: 42)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(Color.tmSurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.tmSurfaceVariant.opacity(0.55), lineWidth: 1))
    }
}

struct TMNavigationDock: View {
    @Binding var selection: SonicTab
    @Environment(\.tmAccent) private var accent

    var body: some View {
        HStack(spacing: 2) {
            ForEach(SonicTab.allCases) { tab in
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) { selection = tab }
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 17, weight: selection == tab ? .semibold : .regular))
                            .frame(width: 52, height: 29)
                            .background {
                                if selection == tab {
                                    Capsule().fill(accent.opacity(0.15))
                                }
                            }
                        Text(tab.rawValue)
                            .font(.system(size: 10, weight: selection == tab ? .bold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(selection == tab ? accent : Color.tmMuted)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 9)
        .padding(.bottom, 4)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24, style: .continuous)
                .fill(Color.tmSurfaceContainerLow)
                .overlay(alignment: .top) {
                    Rectangle().fill(Color.tmSurfaceVariant.opacity(0.55)).frame(height: 0.7)
                }
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

struct TMMiniPlayer: View {
    @EnvironmentObject private var store: MusicStore
    @Environment(\.tmAccent) private var accent
    let open: () -> Void

    var body: some View {
        if let track = store.currentTrack {
            HStack(spacing: 11) {
                Button(action: open) {
                    HStack(spacing: 11) {
                        TMArtwork(track: track, cornerRadius: 12)
                            .frame(width: 43, height: 43)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(track.title)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Color.tmOnSurface)
                                .lineLimit(1)
                            Text(track.artist)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Color.tmMuted)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button { store.togglePlayback() } label: {
                    Image(systemName: store.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Color.tmOnPrimary)
                        .frame(width: 42, height: 42)
                        .background(accent, in: TMWavyCircleShape())
                        .overlay(TMWavyCircleShape().stroke(accent.opacity(0.72), lineWidth: 1.2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(store.isPlaying ? "Pause" : "Play")
                Button { store.next() } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.tmOnSurface)
                        .frame(width: 42, height: 42)
                        .background(Color.tmSurfaceVariant, in: TMWavyCircleShape())
                        .overlay(TMWavyCircleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Next track")
            }
            .padding(.leading, 9)
            .padding(.trailing, 7)
            .padding(.vertical, 7)
            .background(Color.tmSurfaceContainerHigh, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(alignment: .bottomLeading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(accent)
                        .frame(width: proxy.size.width * progress, height: 3)
                }
                .frame(height: 3)
                .clipShape(Capsule())
                .padding(.horizontal, 12)
            }
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.tmOutlineVariant, lineWidth: 1))
            .padding(.horizontal, 12)
            .padding(.top, 7)
            .padding(.bottom, 5)
        }
    }

    private var progress: CGFloat {
        guard store.duration > 0 else { return 0 }
        return CGFloat(min(max(store.currentTime / store.duration, 0), 1))
    }
}

struct TMRoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = UIColor.secondaryLabel
        view.activeTintColor = UIColor.label
        view.prioritizesVideoDevices = false
        return view
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

func tmplayFormatTime(_ value: TimeInterval) -> String {
    guard value.isFinite, value >= 0 else { return "0:00" }
    let seconds = Int(value)
    return "\(seconds / 60):\(String(format: "%02d", seconds % 60))"
}
