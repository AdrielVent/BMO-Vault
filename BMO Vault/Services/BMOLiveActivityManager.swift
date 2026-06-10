import ActivityKit
import Foundation
import OSLog

/// Activities are always accessed from @MainActor, so this wrapper is safe
private class ActivityRef: @unchecked Sendable {
    var activity: Activity<MiniBMOAttributes>?

    nonisolated func updateActivity(_ contentState: MiniBMOAttributes.ContentState) async {
        guard let activity = activity else { return }
        await activity.update(.init(state: contentState, staleDate: nil))
    }

    nonisolated func endActivity(_ contentState: MiniBMOAttributes.ContentState) async {
        guard let activity = activity else { return }
        await activity.end(
            .init(state: contentState, staleDate: nil),
            dismissalPolicy: .immediate
        )
    }
}

/// Manages Live Activity lifecycle for music playback
@MainActor
final class BMOLiveActivityManager {
    static let shared = BMOLiveActivityManager()

    private let logger = Logger(subsystem: "com.adrielvent5.bmovault", category: "LiveActivity")
    private let activityType = "com.adrielvent5.bmovault.playback"
    private let activityRef = ActivityRef()

    private init() {}

    /// Starts a new Live Activity for playback
    func startActivity(
        title: String,
        artist: String,
        elapsedTime: TimeInterval,
        duration: TimeInterval,
        isPlaying: Bool
    ) {
        Task {
            await self.replaceActivity(
                title: title,
                artist: artist,
                elapsedTime: elapsedTime,
                duration: duration,
                isPlaying: isPlaying
            )
        }
    }

    /// Updates the currently running Live Activity
    func updateActivity(
        title: String,
        artist: String,
        elapsedTime: TimeInterval,
        duration: TimeInterval,
        isPlaying: Bool
    ) {
        Task {
            let contentState = Self.contentState(
                title: title,
                artist: artist,
                elapsedTime: elapsedTime,
                duration: duration,
                isPlaying: isPlaying
            )

            guard self.activityRef.activity != nil else {
                await self.replaceActivity(
                    title: title,
                    artist: artist,
                    elapsedTime: elapsedTime,
                    duration: duration,
                    isPlaying: isPlaying
                )
                return
            }

            await self.activityRef.updateActivity(contentState)
        }
    }

    /// Stops the current Live Activity
    func stopActivity() async {
        await endExistingActivityIfNeeded()
        self.logger.info("Live Activity stopped")
    }

    private func replaceActivity(
        title: String,
        artist: String,
        elapsedTime: TimeInterval,
        duration: TimeInterval,
        isPlaying: Bool
    ) async {
        // End any running activity first so we never leak an orphaned
        // Live Activity on the lock screen.
        await endExistingActivityIfNeeded()

        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            self.logger.info("Live Activities are disabled")
            return
        }

        let contentState = Self.contentState(
            title: title,
            artist: artist,
            elapsedTime: elapsedTime,
            duration: duration,
            isPlaying: isPlaying
        )

        do {
            let activity = try Activity.request(
                attributes: MiniBMOAttributes(type: self.activityType),
                content: .init(state: contentState, staleDate: nil),
                pushType: nil
            )
            self.activityRef.activity = activity
            self.logger.info("Live Activity started: \(title, privacy: .public)")
        } catch {
            self.logger.error("Failed to start Live Activity: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func endExistingActivityIfNeeded() async {
        guard self.activityRef.activity != nil else { return }

        await self.activityRef.endActivity(
            MiniBMOAttributes.ContentState(
                title: "Playback Ended",
                artist: "BMO Vault",
                progress: 0,
                isPlaying: false
            )
        )
        self.activityRef.activity = nil
    }

    private static func contentState(
        title: String,
        artist: String,
        elapsedTime: TimeInterval,
        duration: TimeInterval,
        isPlaying: Bool
    ) -> MiniBMOAttributes.ContentState {
        let safeElapsed = max(elapsedTime.isFinite ? elapsedTime : 0, 0)
        let safeDuration = max(duration.isFinite ? duration : 0, 0)
        let progress = safeDuration > 0 ? safeElapsed / safeDuration : 0

        return MiniBMOAttributes.ContentState(
            title: title,
            artist: artist,
            progress: min(max(progress, 0), 1),
            isPlaying: isPlaying,
            elapsedTime: safeElapsed,
            duration: safeDuration,
            lastUpdated: Date()
        )
    }
}
