import Foundation
import UIKit
import Observation
import AVFoundation

/// Centralized battery saver and background activity coordinator.
@Observable
@MainActor
final class BatterySaverService {
    static let shared = BatterySaverService()

    // MARK: - Published Settings (backed by UserDefaults via @AppStorage equivalents)
    var isBatterySaverEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: "batterySaverEnabled") }
        set { UserDefaults.standard.set(newValue, forKey: "batterySaverEnabled") }
    }

    var pauseBackgroundRefresh: Bool {
        get { UserDefaults.standard.bool(forKey: "pauseBackgroundRefresh") }
        set { UserDefaults.standard.set(newValue, forKey: "pauseBackgroundRefresh") }
    }

    var reduceAnimations: Bool {
        get { UserDefaults.standard.bool(forKey: "reduceAnimations") }
        set { UserDefaults.standard.set(newValue, forKey: "reduceAnimations") }
    }

    var stopVideoInAudioOnly: Bool {
        get { UserDefaults.standard.bool(forKey: "stopVideoInAudioOnly") }
        set { UserDefaults.standard.set(newValue, forKey: "stopVideoInAudioOnly") }
    }

    // MARK: - State
    private(set) var isInBackground = false
    private var backgroundObserver: NSObjectProtocol?
    private var foregroundObserver: NSObjectProtocol?

    // MARK: - Init
    private init() {
        setupObservers()
    }

    // MARK: - Lifecycle observers
    private func setupObservers() {
        backgroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.isInBackground = true
                self?.handleDidEnterBackground()
            }
        }

        foregroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.isInBackground = false
            }
        }
    }

    /// Called when app backgrounds. Stops unnecessary work if not playing.
    private func handleDidEnterBackground() {
        guard isBatterySaverEnabled else { return }
        let playback = PlaybackService.shared
        if !playback.isPlaying {
            // Deactivate audio session since nothing is playing
            AudioSessionManager.shared.deactivateIfPossible()
        }
    }

    // MARK: - Query: should YouTube refresh be allowed?
    var shouldAllowYouTubeRefresh: Bool {
        if isInBackground && pauseBackgroundRefresh { return false }
        if isInBackground && isBatterySaverEnabled { return false }
        return true
    }

    // MARK: - Diagnostics
    var backgroundActivityReport: String {
        let playback = PlaybackService.shared
        let session = AVAudioSessionState()
        var lines: [String] = []
        lines.append("=== BMO Background Activity Report ===")
        lines.append("Media Playing: \(playback.isPlaying ? "YES" : "NO")")
        lines.append("Current Track: \(playback.currentMedia?.displayTitle ?? "None")")
        lines.append("Playback Mode: \(playback.isAudioOnly ? "Audio Only" : "Full Video")")
        lines.append("Audio Session: \(session)")
        lines.append("Battery Saver: \(isBatterySaverEnabled ? "ON" : "OFF")")
        lines.append("Pause BG Refresh: \(pauseBackgroundRefresh ? "ON" : "OFF")")
        lines.append("Reduce Animations: \(reduceAnimations ? "ON" : "OFF")")
        lines.append("App in Background: \(isInBackground ? "YES" : "NO")")
        lines.append("Now Playing Updates: Event-driven ✓")
        lines.append("Thumbnail Generation: On demand only ✓")
        lines.append("BMO-Tube BG Refresh: \(shouldAllowYouTubeRefresh ? "Allowed" : "Blocked")")
        return lines.joined(separator: "\n")
    }

    private func AVAudioSessionState() -> String {
        let s = AVAudioSession.sharedInstance()
        if s.secondaryAudioShouldBeSilencedHint { return "Silenced (other app active)" }
        switch s.category {
        case .playback: return "Active (Playback)"
        case .ambient: return "Ambient"
        case .soloAmbient: return "Solo Ambient"
        default: return s.category.rawValue
        }
    }
}
