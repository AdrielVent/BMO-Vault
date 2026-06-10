import AVKit
import SwiftUI
import UniformTypeIdentifiers

struct PlayerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(PlayerViewModel.self) private var viewModel
    @Environment(TagsViewModel.self) private var tagsViewModel
    @Environment(CartridgeStore.self) private var cartridgeStore
    @Environment(LibraryViewModel.self) private var libraryViewModel
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var pendingSeekTime: TimeInterval = 0
    @State private var isSeeking = false
    @State private var showLandscapeControls = false
    @State private var showStudyMarkerComposer = false
    @State private var studyMarkerText = ""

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
    
    @State private var showSoundPresets = false
    @State private var eqEngine = BMOEQEngine.shared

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

    private var isLandscape: Bool {
        verticalSizeClass == .compact
    }

    var body: some View {
        if isLandscape && viewModel.currentMedia?.isVideo == true && !viewModel.isAudioOnly {
            landscapeVideoView
        } else {
            portraitView
        }
    }

    private var landscapeVideoView: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            BMOVideoPlayerView(
                player: viewModel.player,
                title: viewModel.title,
                isPlaying: viewModel.isPlaying
            )
            .ignoresSafeArea()
            .onTapGesture {
                withAnimation {
                    showLandscapeControls.toggle()
                }
            }
            
            if showLandscapeControls {
                VStack {
                    HStack {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "chevron.down.circle.fill")
                                .font(.system(size: 34))
                                .foregroundStyle(.white.opacity(0.8))
                                .padding()
                        }
                        Spacer()
                        if let currentMedia = viewModel.currentMedia {
                            Menu {
                                if libraryViewModel.playlists.isEmpty {
                                    Text("No Playlists Available")
                                } else {
                                    ForEach(libraryViewModel.playlists) { playlist in
                                        Button {
                                            Task {
                                                await libraryViewModel.addMedia(currentMedia, to: playlist)
                                            }
                                        } label: {
                                            Label(playlist.name, systemImage: "text.badge.plus")
                                        }
                                    }
                                }
                            } label: {
                                Image(systemName: "text.badge.plus")
                                    .font(.system(size: 34))
                                    .foregroundStyle(.white.opacity(0.8))
                                    .padding()
                            }
                        }
                    }
                    
                    Spacer()
                    
                    VStack(spacing: 12) {
                        progressSliderView
                        progressTimeLabelsView
                        transportControlsView
                    }
                    .padding()
                    .vaultGlassSurface(cornerRadius: 24)
                    .padding()
                }
            }
        }
        .onAppear {
            showLandscapeControls = false
        }
    }

    private var portraitView: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    playerBezelView
                    
                    modeSwitchView
                    
                    mediaInfoView
                    
                    progressSliderView
                    progressTimeLabelsView
                    studyControlsView
                    
                    transportControlsView

                    secondaryControlsView

                    actionButtonsView

                    speedControlsView
                    
                    if showAddFilesButton || libraryViewModel.mediaFiles.isEmpty {
                        PickToPlayPanel(
                            isImporting: viewModel.isDirectImporting,
                            isAnimating: isBMOImportAnimating,
                            message: viewModel.directImportMessage,
                            hasCurrentMedia: viewModel.currentMedia != nil
                        ) {
                            isFileImporterPresented = true
                        }
                        .padding(.top, 24)

                        directImportErrorView
                    }
                    
                    playbackErrorView

                    Spacer(minLength: 0)
                }
                .padding(18)
                .padding(.bottom, 96)
            }
            .sheet(isPresented: $showSoundPresets) {
                SoundPresetsView()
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
                
                ToolbarItem(placement: .topBarTrailing) {
                    if let currentMedia = viewModel.currentMedia {
                        Menu {
                            MediaItemMenu(media: currentMedia)
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .font(.headline)
                                .foregroundStyle(.white)
                        }
                    }
                }
            }
            .alert("Study Marker", isPresented: $showStudyMarkerComposer) {
                TextField("Note", text: $studyMarkerText)

                Button("Save") {
                    viewModel.addStudyMarker(text: studyMarkerText)
                    studyMarkerText = ""
                }

                Button("Cancel", role: .cancel) {
                    studyMarkerText = ""
                }
            } message: {
                Text(displayedSeekText)
            }
            .task(id: viewModel.currentMedia?.id) {
                if let media = viewModel.currentMedia {
                    if let img = await ArtworkCache.shared.imageAsync(for: media, maxPixelSize: 128) {
                        dominantColor = img.dominantColor()
                    } else {
                        dominantColor = Color.bmoDeepBackground
                    }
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
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(500))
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

    private var mediaInfoView: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(viewModel.title)
                .font(.title2.weight(.black))
                .foregroundColor(.white)
                .lineLimit(1)
            Text(viewModel.subtitle)
                .font(.headline)
                .foregroundColor(BMOTheme.surfaceTeal)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actionButtonsView: some View {
        HStack(spacing: 12) {
            Button {
                showSoundPresets = true
            } label: {
                VStack {
                    Image(systemName: "dial.low.fill")
                    Text(eqEngine.activePreset?.displayName ?? "Custom")
                        .font(.caption)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.white.opacity(0.1))
                .cornerRadius(12)
            }
            
            Menu {
                if let media = viewModel.currentMedia {
                    ForEach(cartridgeStore.cartridges) { cartridge in
                        let inCartridge = cartridge.mediaIDs.contains(media.id)
                        Button {
                            BMOSoundManager.shared.playClick()
                            if inCartridge {
                                cartridgeStore.removeMedia(media.id, from: cartridge.id)
                            } else {
                                cartridgeStore.addMedia(media.id, to: cartridge.id)
                            }
                        } label: {
                            Label(cartridge.name, systemImage: inCartridge ? "checkmark.circle.fill" : "circle")
                        }
                    }
                } else {
                    Text("Nothing playing")
                }
            } label: {
                VStack {
                    Image(systemName: "plus.square.fill.on.square.fill")
                    Text("Add to Cartridge")
                        .font(.caption)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.white.opacity(0.1))
                .cornerRadius(12)
            }
        }
        .foregroundColor(BMOTheme.textPrimary)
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
            mediaDisplayView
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

    @ViewBuilder
    private var mediaDisplayView: some View {
        if viewModel.currentMedia?.isVideo == true && !viewModel.isAudioOnly {
            BMOVideoPlayerView(
                player: viewModel.player,
                title: viewModel.title,
                isPlaying: viewModel.isPlaying
            )
            .frame(height: 232)
            .overlay(CRTEffectOverlay())
        } else {
            BMOFaceEngineView(stateManager: PlaybackService.shared.faceStateManager)
                .overlay(CRTEffectOverlay())
                .frame(height: 250)
                .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private var progressSliderView: some View {
        ZStack(alignment: .center) {
            Slider(
                value: Binding(
                    get: { displayedSeekTime },
                    set: { pendingSeekTime = $0 }
                ),
                in: 0...max(viewModel.duration, 1),
                onEditingChanged: handleSeekEditingChanged
            )
            .tint(BMOTheme.mint)
            .padding(.horizontal, 4)

            if viewModel.isStudyModeEnabled {
                studyMarkerTimelineOverlay
            }
        }
        .frame(height: 40)
    }

    @ViewBuilder
    private var studyMarkerTimelineOverlay: some View {
        let markers = visibleStudyMarkers

        if !markers.isEmpty {
            GeometryReader { proxy in
                ForEach(markers) { marker in
                    Button {
                        viewModel.seek(to: marker)
                    } label: {
                        Image(systemName: marker.kind == .bookmark ? "bookmark.fill" : "note.text")
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(Color.bmoScreenInk)
                            .frame(width: 18, height: 24)
                            .background(Color.bmoYellow, in: Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.black.opacity(0.65), lineWidth: 2)
                            )
                    }
                    .buttonStyle(.plain)
                    .position(
                        x: markerX(for: marker, width: proxy.size.width),
                        y: proxy.size.height * 0.5
                    )
                    .accessibilityLabel("Study marker \(timeText(marker.timestamp))")
                    .accessibilityHint(marker.text)
                }
            }
            .padding(.horizontal, 10)
            .allowsHitTesting(true)
        }
    }

    private var progressTimeLabelsView: some View {
        HStack {
            Text(displayedSeekText)
            Spacer()
            Text(durationText)
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(Color.white.opacity(0.8))
    }

    private var studyControlsView: some View {
        HStack(spacing: 12) {
            Toggle(isOn: Binding(
                get: { viewModel.isStudyModeEnabled },
                set: { viewModel.setStudyModeEnabled($0) }
            )) {
                Label("Study Mode", systemImage: "book.closed.fill")
                    .font(.subheadline.weight(.black))
            }
            .toggleStyle(.button)
            .tint(BMOTheme.mint)

            if viewModel.isStudyModeEnabled {
                Button {
                    studyMarkerText = ""
                    showStudyMarkerComposer = true
                } label: {
                    Label("Mark", systemImage: "bookmark.fill")
                        .font(.subheadline.weight(.black))
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.bmoYellow)
                .foregroundStyle(Color.bmoScreenInk)

                studyMarkerMenu
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.spring(response: 0.24, dampingFraction: 0.85), value: viewModel.isStudyModeEnabled)
    }

    @ViewBuilder
    private var studyMarkerMenu: some View {
        if !visibleStudyMarkers.isEmpty {
            Menu {
                ForEach(visibleStudyMarkers) { marker in
                    Button {
                        viewModel.seek(to: marker)
                    } label: {
                        Label("\(timeText(marker.timestamp)) \(marker.text)", systemImage: "play.fill")
                    }
                }

                Divider()

                ForEach(visibleStudyMarkers) { marker in
                    Button(role: .destructive) {
                        viewModel.removeStudyMarker(marker.id)
                    } label: {
                        Label("Delete \(timeText(marker.timestamp))", systemImage: "trash")
                    }
                }
            } label: {
                Image(systemName: "list.bullet.rectangle")
                    .font(.system(size: 20, weight: .black))
                    .frame(width: 38, height: 34)
            }
        }
    }

    private var visibleStudyMarkers: [MediaFile.StudyMarker] {
        guard viewModel.duration > 0 else { return [] }

        return viewModel.studyMarkers.filter { marker in
            marker.timestamp.isFinite && marker.timestamp >= 0 && marker.timestamp <= viewModel.duration
        }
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
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }

        return String(format: "%d:%02d", minutes, seconds)
    }

    private func markerX(for marker: MediaFile.StudyMarker, width: CGFloat) -> CGFloat {
        guard viewModel.duration > 0, width > 0 else { return 0 }
        let progress = min(max(marker.timestamp / viewModel.duration, 0), 1)
        return CGFloat(progress) * width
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
        .environment(PlayerViewModel())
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

struct SoundPresetsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var eqEngine = BMOEQEngine.shared

    var body: some View {
        NavigationStack {
            List {

                // MARK: Presets
                Section {
                    ForEach(EQPreset.all) { preset in
                        Button {
                            eqEngine.applyPreset(preset)
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(preset.displayName)
                                        .foregroundColor(BMOTheme.textPrimary)
                                    Text(preset.description)
                                        .font(.caption)
                                        .foregroundColor(BMOTheme.textSecondary)
                                }
                                Spacer()
                                if eqEngine.activePreset == preset {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(BMOTheme.accentYellow)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Presets")
                        .foregroundColor(BMOTheme.textSecondary)
                }

                // MARK: Custom Band Sliders
                Section {
                    ForEach(BMOEQEngine.bands.indices, id: \.self) { i in
                        EQBandSliderRow(
                            label: BMOEQEngine.bands[i].label,
                            frequency: BMOEQEngine.bands[i].frequency,
                            gain: Binding(
                                get: { eqEngine.bandGains[i] },
                                set: { newVal in
                                    var gains = eqEngine.bandGains
                                    gains[i] = newVal
                                    eqEngine.bandGains = gains
                                }
                            )
                        )
                    }
                } header: {
                    Text("Custom EQ")
                        .foregroundColor(BMOTheme.textSecondary)
                } footer: {
                    Text("Changes apply in real-time. Gains persist between sessions.")
                        .font(.caption)
                        .foregroundColor(BMOTheme.textSecondary)
                }

                // MARK: Reset
                Section {
                    Button(role: .destructive) {
                        eqEngine.applyPreset(.default)
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                    } label: {
                        Label("Reset to Flat", systemImage: "arrow.counterclockwise")
                    }
                }
            }
            .navigationTitle("Sound Presets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundColor(BMOTheme.accentYellow)
                }
            }
            .bmoBackground()
            .scrollContentBackground(.hidden)
            .tint(BMOTheme.mint)
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - EQ Band Slider Row

private struct EQBandSliderRow: View {
    let label: String
    let frequency: Float
    @Binding var gain: Float

    private var freqLabel: String {
        frequency >= 1_000
            ? String(format: "%.0fk Hz", frequency / 1_000)
            : String(format: "%.0f Hz", frequency)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(BMOTheme.textPrimary)
                Text(freqLabel)
                    .font(.caption)
                    .foregroundColor(BMOTheme.textSecondary)
                Spacer()
                Text(gainText)
                    .font(.caption.monospacedDigit())
                    .foregroundColor(gainColor)
                    .frame(width: 52, alignment: .trailing)
                    .animation(.none, value: gain)
            }

            Slider(value: $gain, in: -24...24, step: 0.5) { editing in
                if !editing {
                    UISelectionFeedbackGenerator().selectionChanged()
                }
            }
            .tint(gainColor)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) EQ band")
        .accessibilityValue(gainText)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: gain = min(gain + 1, 24)
            case .decrement: gain = max(gain - 1, -24)
            @unknown default: break
            }
        }
    }

    private var gainText: String {
        if abs(gain) < 0.1 { return "0 dB" }
        return String(format: "%+.1f dB", gain)
    }

    private var gainColor: Color {
        if gain > 3  { return BMOTheme.accentYellow }
        if gain < -3 { return Color.bmoActionBlue }
        return BMOTheme.mint
    }
}
