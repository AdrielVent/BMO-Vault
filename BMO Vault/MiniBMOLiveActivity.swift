import ActivityKit
import Foundation

// MARK: - Shared Activity Attributes
public struct MiniBMOAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var title: String
        public var artist: String
        public var progress: Double
        public var isPlaying: Bool

        public init(title: String, artist: String = "", progress: Double, isPlaying: Bool) {
            self.title = title
            self.artist = artist
            self.progress = progress
            self.isPlaying = isPlaying
        }
    }

    public var type: String

    public init(type: String) {
        self.type = type
    }
}
