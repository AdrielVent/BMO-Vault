import AppIntents
import Foundation

// MARK: - Live Activity playback controls
//
// These intents are compiled into BOTH the main app and the widget extension.
// The widget uses them for `Button(intent:)` in the Live Activity; the system
// routes execution to the main app process (AudioPlaybackIntent launches the
// app in the background), where the `MAIN_APP` compilation condition is set
// and the real PlaybackService calls run.

struct BMOTogglePlayPauseIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Play/Pause"
    static let description = IntentDescription("Toggles BMO Vault playback.")

    @MainActor
    func perform() async throws -> some IntentResult {
        #if MAIN_APP
        PlaybackService.shared.togglePlayPause()
        #endif
        return .result()
    }
}

struct BMOSkipForward15Intent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Skip Forward 15 Seconds"
    static let description = IntentDescription("Skips forward 15 seconds.")

    @MainActor
    func perform() async throws -> some IntentResult {
        #if MAIN_APP
        PlaybackService.shared.skipForward()
        #endif
        return .result()
    }
}

struct BMOSkipBackward15Intent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Skip Back 15 Seconds"
    static let description = IntentDescription("Skips back 15 seconds.")

    @MainActor
    func perform() async throws -> some IntentResult {
        #if MAIN_APP
        PlaybackService.shared.skipBackward()
        #endif
        return .result()
    }
}

struct BMONextTrackIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Next Track"
    static let description = IntentDescription("Skips to the next track.")

    @MainActor
    func perform() async throws -> some IntentResult {
        #if MAIN_APP
        PlaybackService.shared.skipToNext()
        #endif
        return .result()
    }
}

struct BMOPreviousTrackIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Previous Track"
    static let description = IntentDescription("Restarts or goes to the previous track.")

    @MainActor
    func perform() async throws -> some IntentResult {
        #if MAIN_APP
        PlaybackService.shared.skipToPrevious()
        #endif
        return .result()
    }
}
