import SwiftUI
import UIKit

struct TMNowPlayingScreen: View {
    @EnvironmentObject private var store: MusicStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.tmAccent) private var appAccent
    @AppStorage("tmplay.dynamicColors") private var dynamicColors = true
    @State private var showingQueue = false
    @State private var isScrubbing = false
    @State private var scrubPosition = 0.0

    private var track: MusicTrack? { store.currentTrack }

    private var playerAccent: Color {
        guard dynamicColors, let track else { return appAccent }
        return ArtworkPalette.palette(for: track.paletteIndex).accent
    }

    private var scrubBinding: Binding<Double> {
        Binding(
            get: { isScrubbing ? scrubPosition : store.currentTime },
            set: { scrubPosition = $0 }
        )
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                playerBackdrop
                ScrollView {
                    VStack(spacing: 0) {
                        topBar
                            .padding(.top, 5)
                        if let track {
                            playerContent(track: track, availableSize: geometry.size)
                        } else {
                            TMEmptyState(
                                symbol: "waveform",
                                title: "Nothing playing yet",
                                message: "Import a song from your library and start listening.",
                                actionTitle: "Browse your library",
                                action: { dismiss() }
                            )
                            .padding(.top, 70)
                        }
                    }
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 28)
                }
                .scrollIndicators(.hidden)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .environment(\.tmAccent, playerAccent)
        .background(Color.tmBackground)
        .sheet(isPresented: $showingQueue) {
            TMQueueSheet()
                .environmentObject(store)
                .environment(\.tmAccent, playerAccent)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var playerBackdrop: some View {
        Color.tmBackground.ignoresSafeArea()
    }

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.tmOnSurface)
                    .frame(width: 48, height: 48)
                    .background(Color.tmSurfaceContainerHigh, in: TMWavyCircleShape())
                    .overlay(TMWavyCircleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.2))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close player")
            Spacer()
            VStack(spacing: 3) {
                Text("NOW PLAYING")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(Color.tmOnSurface)
                Text("ON THIS DEVICE")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.1)
                    .foregroundStyle(Color.tmMuted)
            }
            Spacer()
            Button { showingQueue = true } label: {
                Image(systemName: "list.bullet")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.tmOnSurface)
                    .frame(width: 48, height: 48)
                    .background(Color.tmSurfaceContainerHigh, in: TMWavyCircleShape())
                    .overlay(TMWavyCircleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.2))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open playback queue")
        }
        .padding(.horizontal, 21)
        .padding(.bottom, 7)
    }

    private func playerContent(track: MusicTrack, availableSize: CGSize) -> some View {
        let artSize = min(availableSize.width - 62, min(availableSize.height * 0.39, 396))
        return VStack(spacing: 0) {
            TMArtwork(track: track, cornerRadius: 30)
                .frame(width: max(artSize, 250), height: max(artSize, 250))
                .padding(.top, 9)
                .padding(.bottom, 21)
                .id(track.id)
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                .animation(.spring(response: 0.5, dampingFraction: 0.82), value: track.id)

            VStack(spacing: 0) {
                trackInfo(track)
                progressControl
                    .padding(.top, 16)
                playbackControls
                    .padding(.top, 11)
                    .padding(.bottom, 4)
                bottomControls
                    .padding(.top, 4)
            }
            .padding(.horizontal, 18)
            .padding(.top, 20)
            .padding(.bottom, 13)
            .background(Color.tmSurfaceContainerHigh, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .strokeBorder(Color.tmOutlineVariant, lineWidth: 1)
            }
            .padding(.horizontal, 15)
        }
        .animation(.easeInOut(duration: 0.28), value: track.id)
    }

    private func trackInfo(_ track: MusicTrack) -> some View {
        HStack(alignment: .center, spacing: 15) {
            VStack(alignment: .leading, spacing: 6) {
                Text(track.title)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .tracking(-0.55)
                    .foregroundStyle(Color.tmOnSurface)
                    .lineLimit(2)
                    .contentTransition(.opacity)
                Text(track.artist + (track.album == "Single" ? "" : "  ·  \(track.album)"))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.tmMuted)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Image(systemName: track.audioFileName.isEmpty ? "waveform" : "iphone.gen3")
                        .font(.system(size: 9, weight: .semibold))
                    Text(track.audioFileName.isEmpty ? "Local file needed" : "On device")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                }
                .foregroundStyle(playerAccent)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Color.tmSurfaceVariant, in: Capsule())
                .padding(.top, 3)
            }
            Spacer(minLength: 4)
            Button { store.toggleFavorite(track) } label: {
                Image(systemName: store.isFavorite(track) ? "heart.fill" : "heart")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(store.isFavorite(track) ? Color.tmOnPrimary : Color.tmMuted)
                    .frame(width: 50, height: 50)
                    .background(store.isFavorite(track) ? playerAccent : Color.tmSurface, in: TMWavyCircleShape())
                    .overlay(TMWavyCircleShape().stroke(Color.tmOutlineVariant.opacity(0.8), lineWidth: 1.2))
                    .contentShape(TMWavyCircleShape())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(store.isFavorite(track) ? "Remove from favourites" : "Add to favourites")
        }
        .animation(.easeInOut(duration: 0.24), value: track.id)
    }

    private var progressControl: some View {
        VStack(spacing: 1) {
            TMMaterialSlider(
                value: scrubBinding,
                range: 0...max(store.duration, 1),
                accent: playerAccent,
                onEditingChanged: { editing in
                    isScrubbing = editing
                    if !editing { store.seek(to: scrubPosition) }
                }
            )
            HStack {
                Text(tmplayFormatTime(isScrubbing ? scrubPosition : store.currentTime))
                Spacer()
                Text("−\(tmplayFormatTime(max(0, store.duration - (isScrubbing ? scrubPosition : store.currentTime))))")
            }
            .font(.system(size: 11, weight: .medium, design: .rounded).monospacedDigit())
            .foregroundStyle(Color.tmMuted)
        }
    }

    private var playbackControls: some View {
        HStack(spacing: 0) {
            Button { store.toggleShuffle() } label: {
                TMPlayerIconControl(symbol: "shuffle", selected: store.isShuffleEnabled, accent: playerAccent)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(store.isShuffleEnabled ? "Turn shuffle off" : "Turn shuffle on")

            Button { store.previous() } label: {
                TMPlayerIconControl(symbol: "backward.end.fill", selected: false, accent: playerAccent, primary: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Previous track")

            Button { store.togglePlayback() } label: {
                ZStack {
                    Image(systemName: store.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(Color.tmOnPrimary)
                        .offset(x: store.isPlaying ? 0 : 1)
                }
                .frame(width: 76, height: 76)
                .background(playerAccent, in: TMWavyCircleShape())
                .overlay(TMWavyCircleShape().stroke(Color.tmOutlineVariant, lineWidth: 1.8))
                .shadow(color: playerAccent.opacity(0.10), radius: 9, x: 0, y: 3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(store.isPlaying ? "Pause" : "Play")

            Button { store.next() } label: {
                TMPlayerIconControl(symbol: "forward.end.fill", selected: false, accent: playerAccent, primary: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Next track")

            Button { cycleRepeat() } label: {
                TMPlayerIconControl(symbol: store.repeatMode.symbol, selected: store.repeatMode != .off, accent: playerAccent)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Repeat \(store.repeatMode.rawValue.lowercased())")
        }
        .frame(maxWidth: .infinity)
    }

    private var bottomControls: some View {
        HStack(spacing: 9) {
            HStack(spacing: 8) {
                TMRoutePicker()
                    .frame(width: 34, height: 34)
                    .accessibilityLabel("Choose audio output")
                Text("Output")
                    .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(playerAccent)
            }
            .padding(.leading, 10)
            .padding(.trailing, 14)
            .frame(height: 46)
            .background(Color.tmSurface, in: TMWavyCapsuleShape())
            .overlay(TMWavyCapsuleShape().stroke(Color.tmOutlineVariant, lineWidth: 1))
            Spacer(minLength: 8)
            Button { showingQueue = true } label: {
                HStack(spacing: 7) {
                    Image(systemName: "list.bullet")
                    Text("Queue")
                }
                .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(playerAccent)
                    .padding(.horizontal, 17)
                    .frame(height: 46)
                    .background(Color.tmSurface, in: TMWavyCapsuleShape())
                    .overlay(TMWavyCapsuleShape().stroke(Color.tmOutlineVariant, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open playback queue")
        }
    }

    private func cycleRepeat() {
        switch store.repeatMode {
        case .off: store.setRepeatMode(.all)
        case .all: store.setRepeatMode(.one)
        case .one: store.setRepeatMode(.off)
        }
    }
}

private struct TMPlayerIconControl: View {
    let symbol: String
    let selected: Bool
    let accent: Color
    var primary = false

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: primary ? 20 : 16, weight: .semibold))
            .foregroundStyle(primary ? Color.tmOnSurface : (selected ? Color.tmOnPrimary : Color.tmMuted))
            .frame(width: primary ? 60 : 52, height: primary ? 60 : 52)
            .background(primary || !selected ? Color.tmSurface : accent, in: TMWavyCircleShape())
            .overlay(TMWavyCircleShape().stroke(primary || !selected ? Color.tmOutlineVariant : accent.opacity(0.7), lineWidth: selected ? 1.5 : 1.2))
            .contentShape(TMWavyCircleShape())
    }
}

private struct TMMaterialSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let accent: Color
    let onEditingChanged: (Bool) -> Void
    @State private var isEditing = false

    private var fraction: CGFloat {
        guard range.upperBound > range.lowerBound else { return 0 }
        return CGFloat(min(max((value - range.lowerBound) / (range.upperBound - range.lowerBound), 0), 1))
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let x = width * fraction
            let playheadX = min(max(x, 2), max(width - 2, 2))
            ZStack(alignment: .leading) {
                TMWaveformTrackShape()
                    .stroke(Color.tmSurfaceVariant, style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
                    .frame(width: width, height: geometry.size.height)
                TMWaveformTrackShape()
                    .stroke(accent, style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
                    .frame(width: width, height: geometry.size.height)
                    .mask(alignment: .leading) {
                        Rectangle().frame(width: max(x, 0), height: geometry.size.height)
                    }
                Capsule()
                    .fill(accent)
                    .frame(width: isEditing ? 4 : 3, height: isEditing ? 30 : 26)
                    .position(x: playheadX, y: geometry.size.height / 2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        if !isEditing {
                            isEditing = true
                            onEditingChanged(true)
                        }
                        let progress = min(max(gesture.location.x / max(width, 1), 0), 1)
                        value = range.lowerBound + (range.upperBound - range.lowerBound) * progress
                    }
                    .onEnded { _ in
                        isEditing = false
                        onEditingChanged(false)
                    }
            )
            .accessibilityElement()
            .accessibilityLabel("Playback position")
            .accessibilityValue(tmplayFormatTime(value))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: value = min(value + 5, range.upperBound)
                case .decrement: value = max(value - 5, range.lowerBound)
                @unknown default: break
                }
            }
            .animation(.spring(response: 0.24, dampingFraction: 0.72), value: isEditing)
        }
        .frame(height: 34)
    }
}

private struct TMWaveformTrackShape: Shape {
    func path(in rect: CGRect) -> Path {
        let centerY = rect.midY
        let amplitude = min(rect.height * 0.12, 2.8)
        let halfWavelength: CGFloat = 16
        var path = Path()
        path.move(to: CGPoint(x: 0, y: centerY))
        let waveCount = max(Int((rect.width / halfWavelength).rounded()), 1)
        let segment = rect.width / CGFloat(waveCount)
        for step in 0..<waveCount {
            let x = CGFloat(step) * segment
            let polarity: CGFloat = step.isMultiple(of: 2) ? -1 : 1
            let controlHeight = centerY + polarity * amplitude * 1.35
            path.addCurve(
                to: CGPoint(x: x + segment, y: centerY),
                control1: CGPoint(x: x + segment / 3, y: controlHeight),
                control2: CGPoint(x: x + segment * 2 / 3, y: controlHeight)
            )
        }
        return path
    }
}

struct TMQueueSheet: View {
    @EnvironmentObject private var store: MusicStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.tmAccent) private var accent

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Up next")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.tmOnSurface)
                    Text("\(store.queuedTracks.count) songs · On device")
                        .font(.system(size: 12, weight: .medium))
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
                .accessibilityLabel("Close queue")
            }
            .padding(.horizontal, 21)

            if store.queuedTracks.isEmpty {
                TMEmptyState(symbol: "list.bullet", title: "Queue is empty", message: "Play a song or playlist to build your queue.")
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(store.queuedTracks) { track in
                            let isCurrent = store.currentTrackID == track.id
                            HStack(spacing: 11) {
                                Button {
                                    store.play(track, from: store.queuedTracks)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 11) {
                                        TMArtwork(track: track, cornerRadius: 12).frame(width: 48, height: 48)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(track.title)
                                                .font(.system(size: 14, weight: .semibold))
                                                .foregroundStyle(isCurrent ? accent : Color.tmOnSurface)
                                                .lineLimit(1)
                                            Text(isCurrent ? "Playing now · \(track.artist)" : track.artist)
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundStyle(Color.tmMuted)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                if isCurrent {
                                    Image(systemName: "waveform")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(accent)
                                        .frame(width: 36, height: 40)
                                } else {
                                    Button { store.removeFromQueue(track) } label: {
                                        Image(systemName: "minus.circle")
                                            .font(.system(size: 17, weight: .medium))
                                            .foregroundStyle(Color.tmMuted)
                                            .frame(width: 36, height: 40)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Remove \(track.title) from queue")
                                }
                            }
                            .padding(.horizontal, 21)
                            .padding(.vertical, 5)
                        }
                    }
                    .padding(.bottom, 16)
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(.top, 22)
        .background(Color.tmBackground.ignoresSafeArea())
    }
}
