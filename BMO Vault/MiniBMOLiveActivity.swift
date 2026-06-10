import ActivityKit
import Foundation

// MARK: - Shared Activity Attributes
// The widget extension has an identical copy in BMOWidget/BMOWidgetLiveActivity.swift.
// Field names and types MUST stay in sync — ActivityKit matches them by their
// encoded representation.
public struct MiniBMOAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var title: String
        public var artist: String
        public var progress: Double
        public var isPlaying: Bool
        public var elapsedTime: TimeInterval
        public var duration: TimeInterval
        /// Anchor for the widget's auto-ticking timers: at `lastUpdated`,
        /// playback was exactly `elapsedTime` into the track.
        public var lastUpdated: Date

        public init(
            title: String,
            artist: String = "",
            progress: Double,
            isPlaying: Bool,
            elapsedTime: TimeInterval = 0,
            duration: TimeInterval = 0,
            lastUpdated: Date = Date()
        ) {
            self.title = title
            self.artist = artist
            self.progress = progress
            self.isPlaying = isPlaying
            self.elapsedTime = elapsedTime
            self.duration = duration
            self.lastUpdated = lastUpdated
        }
    }

    public var type: String

    public init(type: String) {
        self.type = type
    }
}
