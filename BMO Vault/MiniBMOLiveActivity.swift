import ActivityKit
import Foundation

// MARK: - Shared Activity Attributes
// This file is compiled into BOTH the main app and the widget extension,
// so there is exactly one definition of the Live Activity contract.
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

        /// The moment playback (virtually) started, given the anchor.
        public var startDate: Date {
            lastUpdated.addingTimeInterval(-max(elapsedTime, 0))
        }

        /// The moment playback will end at 1x speed.
        public var endDate: Date {
            startDate.addingTimeInterval(max(duration, elapsedTime, 1))
        }
    }

    public var type: String

    public init(type: String) {
        self.type = type
    }
}

// MARK: - Now Playing snapshot (home-screen widget)
// Written by the main app whenever playback state changes; read by the
// BMOWidget timeline provider through the shared App Group container.
public struct NowPlayingSnapshot: Codable, Sendable {
    public var title: String
    public var artist: String
    public var isPlaying: Bool
    public var elapsedTime: TimeInterval
    public var duration: TimeInterval
    public var updatedAt: Date

    public init(
        title: String,
        artist: String,
        isPlaying: Bool,
        elapsedTime: TimeInterval,
        duration: TimeInterval,
        updatedAt: Date = Date()
    ) {
        self.title = title
        self.artist = artist
        self.isPlaying = isPlaying
        self.elapsedTime = elapsedTime
        self.duration = duration
        self.updatedAt = updatedAt
    }

    /// Estimated playback progress (0...1) at the given reference date.
    public func progress(at referenceDate: Date = Date()) -> Double {
        guard duration > 0 else { return 0 }
        var elapsed = elapsedTime
        if isPlaying {
            elapsed += referenceDate.timeIntervalSince(updatedAt)
        }
        return min(max(elapsed / duration, 0), 1)
    }

    /// Estimated track end date when playing at 1x speed.
    public var estimatedEndDate: Date {
        updatedAt.addingTimeInterval(max(duration - elapsedTime, 0))
    }

    // MARK: Shared storage

    private static let appGroupID = "group.com.bmovault.shared"

    public static var storeURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?
            .appendingPathComponent("Library/now_playing.json")
    }

    public static func load() -> NowPlayingSnapshot? {
        guard let url = storeURL,
              let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(NowPlayingSnapshot.self, from: data)
    }

    public func save() {
        guard let url = Self.storeURL else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(self) else { return }
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? data.write(to: url, options: .atomic)
    }

    public static func clear() {
        guard let url = storeURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
