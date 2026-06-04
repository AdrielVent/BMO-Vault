import AVKit
import SwiftUI
import UniformTypeIdentifiers

struct PlayerView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var viewModel: PlayerViewModel
    @EnvironmentObject private var libraryViewModel: LibraryViewModel
    @State private var pendingSeekTime: TimeInterval = 0
    @State private var isSeeking = false

    @State private var isFileImporterPresented = false
    @State private var isBMOImportAnimating = false
    @State private var directImportReport: MediaImportReport?
    @State private var dominantColor: Color = Color.bmoDeepBackground
    @State private var isGlitching = false
    @AppStorage("showAddFilesButton") private var showAddFilesButton: Bool = false

    private var bmoFaceState: BMOState {
        if isGlitching { return .glitching }
        if viewModel.errorMessage != nil { return .error }
        if viewModel.isPlaying { return .playing }
        return .sleeping
    }

    private var shouldShowDirectImportReportError: Bool {
        guard let report = directImportReport else { return false }
        return report.failureCount > 0 && report.importedCount == 0 && report.duplicateCount == 0
    }

    private var displayedSeekTime: TimeInterval {
        isSeeking ? pendingSeekTime : viewModel.currentTime
    }

    private var displayedSeekText: String {
        timeText(displayedSeekTime)
    }

    private var durationText: String {
        timeText(viewModel.duration)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    playerBezelView

                    if showAddFilesButton || libraryViewModel.mediaFiles.isEmpty {
                        PickToPlayPanel(
                            isImporting: viewModel.isDirectImporting,
                            isAnimating: isBMOImportAnimating,
                            message: viewModel.directImportMessage,
                            hasCurrentMedia: viewModel.currentMedia != nil
                        ) {
                            isFileImporterPresented = true
                        }

                        directImportErrorView
                    }
                    transportControlsView

                    secondaryControlsView

                    speedControlsView
                    
                    playbackErrorView

                    Spacer(minLength: 0)
                }
                .padding(18)
                .padding(.bottom, 96)
            }
            .background(
                LinearGradient(
                    colors: [dominantColor.opacity(0.8), Color.bmoDeepBackground],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 1.0), value: dominantColor)
            )
            .navigationTitle("Player")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.headline)
                            .foregroundStyle(.white)
                    }
                }
            }
            .task(id: viewModel.currentMedia?.id) {
                if let data = viewModel.currentMedia?.artworkData,
                   let img = UIImage(data: data) {
                    dominantColor = img.dominantColor()
                } else {
                    dominantColor = Color.bmoDeepBackground
                }
            }
            .onChange(of: viewModel.currentTime) { _, newValue in
                if !isSeeking {
                    pendingSeekTime = newValue
                }
            }
            .onChange(of: viewModel.currentMedia) { _, _ in
                isGlitching = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    isGlitching = false
                }
            }

            .fileImporter(
                isPresented: $isFileImporterPresented,
                allowedContentTypes: UTType.bmoSupportedMediaTypes,
                allowsMultipleSelection: false
            ) { result in
                handlePickedFile(result)
            }
        }
    }

    @ViewBuilder
    private var directImportErrorView: some View {
        if shouldShowDirectImportReportError, let report = directImportReport {
            BMOInlineWarningView(message: report.summary)
        }
    }

    private var transportControlsView: some View {
        HStack(spacing: 18) {
            ChunkyButton(tint: .bmoYellow) {
                viewModel.skipBackward()
            } label: {
                Image(systemName: "gobackward.15")
            }

            ChunkyButton(tint: .bmoRed, isProminent: true) {
                viewModel.togglePlayPause()
            } label: {
                Image(systemName: viewModel.isPlaying ? "pause.fill" : "play.fill")
            }

            ChunkyButton(tint: .bmoGreenButton) {
                BMOSoundManager.shared.playClick()
                viewModel.skipForward()
            } label: {
                Image(systemName: "goforward.15")
            }
        }
    }


    @ViewBuilder
    private var playbackErrorView: some View {
        if let errorMessage = viewModel.errorMessage {
            BMOInlineWarningView(message: errorMessage)
        }
    }

    private var playerBezelView: some View {
        BMOBezelView {
            VStack(spacing: 18) {
                BMOFaceView(state: bmoFaceState)
                titleStackView
                mediaDisplayView
                modeSwitchView
                progressSliderView
                progressTimeLabelsView
            }
        }
    }

    @ViewBuilder
    private var modeSwitchView: some View {
        if viewModel.currentMedia?.isVideo == true {
            Picker("Playback Mode", selection: Binding(
                get: { viewModel.isAudioOnly },
                set: { viewModel.setAudioOnly($0) }
            )) {
                Text("Video").tag(false)
                Text("Audio").tag(true)
            }
            .pickerStyle(.segmented)
        }
    }

    private var titleStackView: some View {
        VStack(spacing: 6) {
            Text(viewModel.title)
                .font(.system(.title2, design: .rounded, weight: .black))
                .lineLimit(2)
                .multilineTextAlignment(.center)

            Text(viewModel.subtitle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.bmoScreenInk.opacity(0.68))
        }
    }

    @ViewBuilder
    private var mediaDisplayView: some View {
        if viewModel.currentMedia?.isVideo == true && !viewModel.isAudioOnly {
            BMOVideoPlayerView(
                player: viewModel.player,
                title: viewModel.title,
                isPlaying: viewModel.isPlaying
            )
            .overlay(CRTEffectOverlay())
        } else {
            SpinningVinylView(
                artworkData: viewModel.currentMedia?.artworkData,
                isPlaying: viewModel.isPlaying
            )
            .overlay(CRTEffectOverlay())
            .frame(height: 250)
        }
    }

    private var progressSliderView: some View {
        Slider(
            value: Binding(
                get: { displayedSeekTime },
                set: { pendingSeekTime = $0 }
            ),
            in: 0...max(viewModel.duration, 1),
            onEditingChanged: handleSeekEditingChanged
        )
        .tint(Color.bmoActionBlue)
    }

    private var progressTimeLabelsView: some View {
        HStack {
            Text(displayedSeekText)
            Spacer()
            Text(durationText)
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(Color.bmoScreenInk.opacity(0.7))
    }

    private var speedTitle: String {
        "Speed \(rateTitle(viewModel.playbackRate))"
    }

    private func rateTitle(_ rate: Float) -> String {
        String(format: "%.2gx", rate)
    }

    private func timeText(_ value: TimeInterval) -> String {
        guard value.isFinite, value > 0 else { return "0:00" }
        let totalSeconds = Int(value.rounded())
        return String(format: "%d:%02d", totalSeconds / 60, totalSeconds % 60)
    }

    private func handleSeekEditingChanged(_ editing: Bool) {
        isSeeking = editing

        if !editing {
            viewModel.seek(to: pendingSeekTime)
        }
    }

    private func handlePickedFile(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            let accessedURLs = urls.filter { $0.startAccessingSecurityScopedResource() }
            
            Task { @MainActor in
                directImportReport = nil

                withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                    isBMOImportAnimating = true
                }

                let report = await viewModel.importAndPlay(urls: urls)
                
                for url in accessedURLs {
                    url.stopAccessingSecurityScopedResource()
                }
                
                directImportReport = report
                await libraryViewModel.loadLibrary()

                try? await Task.sleep(nanoseconds: 850_000_000)

                withAnimation(.easeOut(duration: 0.22)) {
                    isBMOImportAnimating = false
                }
            }
        case .failure(let error):
            directImportReport = MediaImportReport(
                failures: [
                    MediaImportFailure(sourceName: "Player Picker", reason: error.localizedDescription)
                ]
            )
        }
    }
}

private struct PickToPlayPanel: View {
    let isImporting: Bool
    let isAnimating: Bool
    let message: String?
    let hasCurrentMedia: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                BMOImportPulseView(isActive: isImporting || isAnimating)

                VStack(alignment: .leading, spacing: 4) {
                    Text(hasCurrentMedia ? "Pick Another File" : "Pick File to Play")
                        .font(.headline.weight(.black))

                    Text(message ?? "Choose a local MP3, M4A, AAC, WAV, MP4, or MOV.")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.bmoCream.opacity(0.72))
                        .lineLimit(2)
                }

                Spacer(minLength: 0)
            }

            Button(action: action) {
                HStack(spacing: 10) {
                    Image(systemName: isImporting ? "hourglass" : "plus.rectangle.on.folder")
                    Text(isImporting ? "Copying Into Vault" : "Pick File to Play")
                }
                .font(.headline.weight(.black))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.bmoYellow, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.black.opacity(0.78), lineWidth: 4)
                )
                .foregroundStyle(.black)
            }
            .buttonStyle(.plain)
            .disabled(isImporting)
        }
        .roundedHUD()
    }
}

private struct BMOImportPulseView: View {
    let isActive: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.bmoScreen)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.black.opacity(0.72), lineWidth: 3)
                )

            HStack(spacing: 5) {
                ForEach(0..<4, id: \.self) { index in
                    Capsule()
                        .fill(index == 2 ? Color.bmoActionBlue : Color.bmoGreenButton)
                        .frame(width: 7, height: isActive ? CGFloat(16 + (index % 2) * 14) : 18)
                        .scaleEffect(y: isActive ? 0.72 + CGFloat(index) * 0.12 : 1)
                        .animation(
                            isActive
                                ? .easeInOut(duration: 0.48).repeatForever(autoreverses: true).delay(Double(index) * 0.08)
                                : .default,
                            value: isActive
                        )
                }
            }
        }
        .frame(width: 58, height: 48)
        .accessibilityHidden(true)
    }
}

private struct BMOInlineWarningView: View {
    let message: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.bmoYellow)

            Text(message)
                .font(.subheadline.weight(.semibold))

            Spacer(minLength: 0)
        }
        .roundedHUD()
    }
}

extension PlayerView {
    @ViewBuilder
    private var speedControlsView: some View {
        HStack(spacing: 12) {
            Label(speedTitle, systemImage: "speedometer")
                .font(.headline.weight(.black))

            Spacer()

            Menu {
                ForEach(viewModel.supportedPlaybackRates, id: \.self) { rate in
                    Button(rateTitle(rate)) {
                        viewModel.setPlaybackRate(rate)
                    }
                }
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 20, weight: .black))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .roundedHUD()
    }

    @ViewBuilder
    private var secondaryControlsView: some View {
        HStack(spacing: 14) {
            Button {
                BMOSoundManager.shared.playClick()
                viewModel.skipToPrevious()
            } label: {
                Image(systemName: "backward.end.fill")
            }
            .disabled(!viewModel.canSkipToPrevious)

            Spacer()

            Button {
                BMOSoundManager.shared.playClick()
                viewModel.toggleShuffle()
            } label: {
                Image(systemName: "shuffle")
                    .foregroundStyle(viewModel.isShuffleEnabled ? Color.bmoGreenButton : Color.bmoCream)
            }

            Button {
                BMOSoundManager.shared.playClick()
                viewModel.toggleRepeatMode()
            } label: {
                Image(systemName: viewModel.repeatMode.systemImage)
                    .foregroundStyle(viewModel.repeatMode.isEnabled ? Color.bmoGreenButton : Color.bmoCream)
            }
            .accessibilityLabel(viewModel.repeatMode.title)

            Spacer()

            Button {
                BMOSoundManager.shared.playClick()
                viewModel.skipToNext()
            } label: {
                Image(systemName: "forward.end.fill")
            }
            .disabled(!viewModel.canSkipToNext)
        }
        .font(.system(size: 22, weight: .black))
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .roundedHUD()
    }


}

#if DEBUG_PREVIEWS



#Preview {
    PlayerView()
        .environmentObject(PlayerViewModel())
}

#endif

// MARK: - CRT Overlay
struct CRTEffectOverlay: View {
    var body: some View {
        LinearGradient(
            gradient: Gradient(colors: [
                Color.black.opacity(0.0),
                Color.black.opacity(0.05),
                Color.black.opacity(0.0)
            ]),
            startPoint: .top,
            endPoint: .bottom
        )
        .background(
            GeometryReader { proxy in
                Path { path in
                    let step: CGFloat = 3
                    for y in stride(from: 0, to: proxy.size.height, by: step) {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: proxy.size.width, y: y))
                    }
                }
                .stroke(Color.black.opacity(0.12), lineWidth: 0.5)
            }
        )
        .allowsHitTesting(false)
        .blendMode(.multiply)
    }
}
