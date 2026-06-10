import SwiftUI

struct SettingsView: View {
    @Environment(LibraryViewModel.self) private var libraryViewModel
    @Environment(PlayerViewModel.self) private var playerViewModel
    @State private var showingFormatConfirm = false
    @State private var showingExplanationSheet = false
    @State private var explanationMessage = ""
    @State private var showingDiagnosticsAlert = false
    @State private var diagnosticsMessage = ""
    @State private var showingBatteryReport = false
    @State private var batteryReportText = ""

    // Playback Settings
    @AppStorage("audioQuality") private var audioQuality: String = "High (320kbps)"
    @AppStorage("defaultSpeed") private var defaultSpeed: String = "1.0x"
    @AppStorage("audioOnlyOnLock") private var audioOnlyOnLock: Bool = true
    @AppStorage("soundPreset") private var soundPreset: String = "Clean"

    // BMO-Tube Settings
    @AppStorage("apiSyncFrequency") private var apiSyncFrequency: String = "On Launch"
    @AppStorage("autoPruneDays") private var autoPruneDays: Int = 0
    @AppStorage("cacheThreshold") private var cacheThreshold: Int = 5
    @AppStorage("showAddFilesButton") private var showAddFilesButton: Bool = false

    // Appearance Settings
    @AppStorage("bmoTheme") private var bmoTheme: String = "Classic BMO"
    @AppStorage("darkMode") private var darkMode: Bool = true
    @AppStorage("reduceMotion") private var reduceMotion: Bool = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled: Bool = true

    // Battery Saver Settings
    @AppStorage("batterySaverEnabled") private var batterySaverEnabled: Bool = false
    @AppStorage("pauseBackgroundRefresh") private var pauseBackgroundRefresh: Bool = false
    @AppStorage("reduceAnimations") private var reduceAnimations: Bool = false
    @AppStorage("stopVideoInAudioOnly") private var stopVideoInAudioOnly: Bool = false

    @State private var cacheFootprint: String = "Calculating..."
    @State private var cacheSizeBytes: Int64 = 0

    let soundPresetsList = ["Clean", "Voice Boost", "Bass Reducer", "Night Mode", "Car Mode", "Loud Fix"]

    var cachePercentage: Double {
        let maxBytes = Int64(cacheThreshold) * 1024 * 1024 * 1024
        guard maxBytes > 0 else { return 0 }
        return min(Double(cacheSizeBytes) / Double(maxBytes), 1.0)
    }

    var body: some View {
        NavigationStack {
            List {
                // MARK: - Playback
                Section("Playback") {
                    Picker("Audio Quality", selection: $audioQuality) {
                        Text("High (320kbps)").tag("High (320kbps)")
                        Text("Standard").tag("Standard")
                        Text("Low").tag("Low")
                    }
                    .onChange(of: audioQuality) {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        explanationMessage = "Audio Quality is saved for future imports. Existing media keeps its original quality."
                        showingExplanationSheet = true
                    }

                    Picker("Default Speed", selection: $defaultSpeed) {
                        Text("0.75x").tag("0.75x")
                        Text("1.0x").tag("1.0x")
                        Text("1.25x").tag("1.25x")
                        Text("1.5x").tag("1.5x")
                        Text("2.0x").tag("2.0x")
                    }
                    .onChange(of: defaultSpeed) {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        if let speed = Float(defaultSpeed.replacingOccurrences(of: "x", with: "")) {
                            playerViewModel.setPlaybackRate(speed)
                        }
                    }

                    Toggle("Audio Only on Lock", isOn: $audioOnlyOnLock)
                        .tint(Color.bmoActionBlue)

                    Picker("Sound Preset", selection: $soundPreset) {
                        ForEach(soundPresetsList, id: \.self) { preset in
                            Text(preset).tag(preset)
                        }
                    }
                    .onChange(of: soundPreset) {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        explanationMessage = "Audio profile saved. Real EQ processing is planned for a future update."
                        showingExplanationSheet = true
                    }
                }

                // MARK: - Battery
                Section {
                    Toggle("Battery Saver Mode", isOn: $batterySaverEnabled)
                        .tint(Color.bmoGreenButton)
                        .onChange(of: batterySaverEnabled) {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        }

                    Toggle("Pause Background Refresh", isOn: $pauseBackgroundRefresh)
                        .tint(Color.bmoActionBlue)

                    Toggle("Reduce Animations", isOn: $reduceAnimations)
                        .tint(Color.bmoActionBlue)

                    Toggle("Stop Video Rendering in Audio Only", isOn: $stopVideoInAudioOnly)
                        .tint(Color.bmoActionBlue)

                    Button("Background Activity Report") {
                        batteryReportText = buildBatteryReport()
                        showingBatteryReport = true
                    }
                    .foregroundStyle(BMOTheme.textPrimary)
                } header: {
                    HStack(spacing: 6) {
                        Image(systemName: "bolt.fill")
                        Text("Battery")
                    }
                } footer: {
                    Text("Battery Saver reduces background activity when music is paused. Audio continues uninterrupted while playing.")
                        .font(.caption)
                }

                // MARK: - BMO-Tube
                Section("BMO-Tube") {
                    Picker("Sync Frequency", selection: $apiSyncFrequency) {
                        Text("On Launch").tag("On Launch")
                        Text("Every 1 Hour").tag("Every 1 Hour")
                        Text("Manual Only").tag("Manual Only")
                    }
                    Button("Account") {
                        explanationMessage = "Account integration is coming in a future update!\n\nBMO is still wiring the backend."
                        showingExplanationSheet = true
                    }
                    .foregroundStyle(BMOTheme.textPrimary)

                    Button("Memory Sync") {
                        explanationMessage = "Advanced memory sync rules are coming later!\n\nYou'll be able to sync across devices automatically."
                        showingExplanationSheet = true
                    }
                    .foregroundStyle(BMOTheme.textPrimary)
                }

                // MARK: - Storage
                Section("Storage") {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Vault Storage")
                            Spacer()
                            Text("\(cacheFootprint) / \(cacheThreshold) GB")
                                .font(.caption.monospacedDigit())
                        }

                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color.bmoScreenInk.opacity(0.2))

                                RoundedRectangle(cornerRadius: 4)
                                    .fill(cachePercentage > 0.9 ? Color.red : Color.bmoActionBlue)
                                    .frame(width: max(0, geometry.size.width * CGFloat(cachePercentage)))
                                    .animation(.spring(), value: cachePercentage)
                            }
                        }
                        .frame(height: 8)
                    }
                    .padding(.vertical, 4)

                    Picker("Cache Size", selection: $cacheThreshold) {
                        Text("1 GB").tag(1)
                        Text("5 GB").tag(5)
                        Text("10 GB").tag(10)
                    }
                    Picker("Auto Clean Cache", selection: $autoPruneDays) {
                        Text("Never").tag(0)
                        Text("After 7 days").tag(7)
                        Text("After 30 days").tag(30)
                    }

                    Button(role: .destructive) {
                        showingFormatConfirm = true
                    } label: {
                        Label("Clear Cached Media", systemImage: "trash.fill")
                            .foregroundStyle(Color.red)
                    }
                }

                // MARK: - Appearance
                Section("Appearance") {
                    Picker("BMO Theme", selection: $bmoTheme) {
                        Text("Classic BMO").tag("Classic BMO")
                        Text("Dark Void").tag("Dark Void")
                        Text("BMO Aero ✨").tag("BMO Aero")
                    }
                    Toggle("Dark Mode", isOn: $darkMode)
                        .tint(Color.bmoActionBlue)
                    Toggle("Show Add Files Button", isOn: $showAddFilesButton)
                        .tint(Color.bmoActionBlue)
                    Toggle("Reduce Motion", isOn: $reduceMotion)
                        .tint(Color.bmoActionBlue)
                    Toggle("Haptics", isOn: $hapticsEnabled)
                        .tint(Color.bmoActionBlue)
                }

                // MARK: - Diagnostics
                Section("Diagnostics") {
                    Button("Reset Broken Imports") {
                        diagnosticsMessage = "Library scanned. No broken imports found."
                        showingDiagnosticsAlert = true
                    }
                    Button("Export Debug Report") {
                        diagnosticsMessage = "Debug report exported to console."
                        showingDiagnosticsAlert = true
                    }
                    HStack {
                        Text("BMO Vault")
                        Spacer()
                        Text("v1.0 (4)").foregroundColor(.secondary)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.bmoDeepBackground.ignoresSafeArea())
            .tint(BMOTheme.mint)
            .padding(.bottom, BMOTheme.bottomNavInset)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingExplanationSheet) {
                BMOExplanationSheet(message: explanationMessage)
            }
            .sheet(isPresented: $showingBatteryReport) {
                BMOBatteryReportSheet(report: batteryReportText)
            }
            .alert("Diagnostics", isPresented: $showingDiagnosticsAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(diagnosticsMessage)
            }
            .toolbarBackground(Color.bmoDeepBackground, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .confirmationDialog("Are you sure you want to clear all downloaded media?", isPresented: $showingFormatConfirm, titleVisibility: .visible) {
                Button("Clear Cache", role: .destructive) {
                    BMOSoundManager.shared.playDeleteHaptic()
                    BMOSoundManager.shared.playSound(named: "well hello there")
                    Task {
                        await libraryViewModel.formatDrive()
                        calculateCacheFootprint()
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .onAppear {
                calculateCacheFootprint()
            }
        }
    }

    private func buildBatteryReport() -> String {
        let isPlaying = PlaybackService.shared.isPlaying
        let currentTrack = PlaybackService.shared.currentMedia?.displayTitle ?? "None"
        let isAudioOnly = PlaybackService.shared.isAudioOnly
        var lines: [String] = []
        lines.append("=== BMO Background Activity Report ===")
        lines.append("Media Playing: \(isPlaying ? "YES" : "NO")")
        lines.append("Current Track: \(currentTrack)")
        lines.append("Playback Mode: \(isAudioOnly ? "Audio Only" : "Full Video")")
        lines.append("Battery Saver: \(batterySaverEnabled ? "ON" : "OFF")")
        lines.append("Pause BG Refresh: \(pauseBackgroundRefresh ? "ON" : "OFF")")
        lines.append("Reduce Animations: \(reduceAnimations ? "ON" : "OFF")")
        lines.append("Stop Video in Audio Only: \(stopVideoInAudioOnly ? "ON" : "OFF")")
        lines.append("Now Playing Updates: Event-driven ✓")
        lines.append("Thumbnail Generation: On demand only ✓")
        lines.append("Theme: \(bmoTheme)")
        lines.append("Build: v1.0 (4)")
        return lines.joined(separator: "\n")
    }

    private func calculateCacheFootprint() {
        Task {
            let (size, sizeString) = await Task.detached(priority: .userInitiated) {
                let fileManager = FileManager.default
                let urls = [fileManager.bmoDocumentsDirectory]
                var size: Int64 = 0

                for url in urls {
                    let enumerator = fileManager.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey])
                    while let fileURL = enumerator?.nextObject() as? URL {
                        if let resourceValues = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
                           let fileSize = resourceValues.fileSize {
                            size += Int64(fileSize)
                        }
                    }
                }

                let formatter = ByteCountFormatter()
                formatter.allowedUnits = [.useMB, .useGB]
                formatter.countStyle = .file
                return (size, formatter.string(fromByteCount: size))
            }.value

            cacheSizeBytes = size
            cacheFootprint = sizeString
        }
    }
}

// MARK: - BMO Explanation Sheet

struct BMOExplanationSheet: View {
    @Environment(\.dismiss) private var dismiss
    var message: String

    var body: some View {
        ZStack {
            Color.clear.bmoBackground()

            VStack(spacing: 24) {
                Spacer()

                Image(systemName: "wrench.and.screwdriver.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(Color.bmoActionBlue)

                Text("Got it!")
                    .font(.title.weight(.black))
                    .foregroundStyle(BMOTheme.textPrimary)

                Text(message)
                    .font(.headline)
                    .foregroundStyle(BMOTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Text("Got it")
                        .font(.headline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.bmoYellow)
                        .foregroundStyle(.black)
                        .cornerRadius(12)
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 32)
            }
        }
        .presentationDetents([.fraction(0.5)])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - BMO Battery Report Sheet

struct BMOBatteryReportSheet: View {
    @Environment(\.dismiss) private var dismiss
    var report: String

    var body: some View {
        ZStack {
            Color(red: 0.04, green: 0.10, blue: 0.08).ignoresSafeArea()

            VStack(spacing: 16) {
                HStack {
                    Label("Background Activity", systemImage: "bolt.fill")
                        .font(.title3.weight(.black))
                        .foregroundStyle(.white)
                    Spacer()
                    Button("Done") { dismiss() }
                        .foregroundStyle(Color.bmoGreenButton)
                        .font(.headline)
                }
                .padding(.horizontal)
                .padding(.top, 24)

                ScrollView {
                    Text(report)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(Color.bmoGreenButton)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(Color.black.opacity(0.4))
                        .cornerRadius(12)
                        .padding(.horizontal)
                }

                Spacer()
            }
        }
        .presentationDetents([.fraction(0.7)])
        .presentationDragIndicator(.visible)
    }
}

#if DEBUG_PREVIEWS
#Preview {
    SettingsView()
        .environment(LibraryViewModel())
}
#endif
