import Foundation

actor PlaybackPositionManager {
    static let shared = PlaybackPositionManager()

    private struct PositionRecord: Codable, Sendable {
        var mediaID: MediaFile.ID
        var seconds: TimeInterval
        var updatedAt: Date
    }

    private let fileManager: FileManager
    private let storeURL: URL
    private var positions: [MediaFile.ID: PositionRecord] = [:]
    private var hasLoaded = false

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager

        let baseURL = fileManager.bmoAppGroupContainerURL ?? fileManager.bmoDocumentsDirectory
        self.storeURL = baseURL
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("playback_positions.json", isDirectory: false)
    }

    func position(for mediaID: MediaFile.ID) async -> TimeInterval? {
        try? loadIfNeeded()
        let value = positions[mediaID]?.seconds ?? 0
        return value > 1 ? value : nil
    }

    func savePosition(_ seconds: TimeInterval, duration: TimeInterval, for mediaID: MediaFile.ID) async {
        guard seconds.isFinite, seconds >= 0 else { return }

        let resolvedDuration = duration.isFinite ? duration : 0
        let clampedSeconds = min(max(seconds, 0), max(resolvedDuration, seconds))

        if resolvedDuration > 0, clampedSeconds >= resolvedDuration - 3 {
            await clearPosition(for: mediaID)
            return
        }

        try? loadIfNeeded()
        positions[mediaID] = PositionRecord(
            mediaID: mediaID,
            seconds: clampedSeconds,
            updatedAt: Date()
        )
        try? save()
    }

    func clearPosition(for mediaID: MediaFile.ID) async {
        try? loadIfNeeded()
        positions.removeValue(forKey: mediaID)
        try? save()
    }

    private func loadIfNeeded() throws {
        guard !hasLoaded else { return }
        hasLoaded = true

        guard fileManager.fileExists(atPath: storeURL.path) else {
            positions = [:]
            return
        }

        let data = try Data(contentsOf: storeURL)
        let records = try JSONDecoder().decode([PositionRecord].self, from: data)
        positions = Dictionary(uniqueKeysWithValues: records.map { ($0.mediaID, $0) })
    }

    private func save() throws {
        try fileManager.bmoEnsureParentDirectoryExists(for: storeURL)

        let records = positions.values.sorted { $0.updatedAt > $1.updatedAt }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        let data = try encoder.encode(records)
        try data.write(to: storeURL, options: [.atomic])
    }
}
