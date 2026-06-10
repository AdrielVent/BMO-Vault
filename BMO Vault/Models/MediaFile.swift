import Foundation

struct MediaFile: Identifiable, Codable, Hashable, Sendable {
    enum MediaKind: String, Codable, CaseIterable, Hashable, Sendable {
        case audio
        case video
    }

    enum PlaybackPreference: String, Codable, CaseIterable, Hashable, Sendable {
        case fullMedia
        case audioOnly
    }

    struct StudyMarker: Identifiable, Codable, Hashable, Sendable {
        enum MarkerKind: String, Codable, CaseIterable, Hashable, Sendable {
            case note
            case bookmark
        }

        var id: UUID
        var timestamp: TimeInterval
        var text: String
        var kind: MarkerKind
        var createdAt: Date

        init(
            id: UUID = UUID(),
            timestamp: TimeInterval,
            text: String,
            kind: MarkerKind = .note,
            createdAt: Date = Date()
        ) {
            self.id = id
            self.timestamp = max(0, timestamp)
            self.text = text
            self.kind = kind
            self.createdAt = createdAt
        }
    }

    let id: UUID
    var originalFilename: String
    var storedFilename: String
    var fileExtension: String
    var contentTypeIdentifier: String
    var sha256: String?
    var kind: MediaKind
    var title: String
    var artist: String?
    var albumTitle: String?
    var artworkData: Data?
    var duration: TimeInterval
    var fileSize: Int64
    var importedAt: Date
    var lastPlayedAt: Date?
    var playCount: Int
    var isFavorite: Bool
    var isHiddenFromMemory: Bool
    var tagIDs: [Tag.ID]
    var playbackPreference: PlaybackPreference
    var studyMarkers: [StudyMarker]

    init(
        id: UUID = UUID(),
        originalFilename: String,
        storedFilename: String,
        fileExtension: String,
        contentTypeIdentifier: String,
        sha256: String? = nil,
        kind: MediaKind,
        title: String,
        artist: String? = nil,
        albumTitle: String? = nil,
        artworkData: Data? = nil,
        duration: TimeInterval = 0,
        fileSize: Int64 = 0,
        importedAt: Date = Date(),
        lastPlayedAt: Date? = nil,
        playCount: Int = 0,
        isFavorite: Bool = false,
        isHiddenFromMemory: Bool = false,
        tagIDs: [Tag.ID] = [],
        playbackPreference: PlaybackPreference = .fullMedia,
        studyMarkers: [StudyMarker] = []
    ) {
        self.id = id
        self.originalFilename = originalFilename
        self.storedFilename = storedFilename
        self.fileExtension = fileExtension
        self.contentTypeIdentifier = contentTypeIdentifier
        self.sha256 = sha256
        self.kind = kind
        self.title = title
        self.artist = artist
        self.albumTitle = albumTitle
        self.artworkData = artworkData
        self.duration = duration
        self.fileSize = fileSize
        self.importedAt = importedAt
        self.lastPlayedAt = lastPlayedAt
        self.playCount = playCount
        self.isFavorite = isFavorite
        self.isHiddenFromMemory = isHiddenFromMemory
        self.tagIDs = tagIDs
        self.playbackPreference = playbackPreference
        self.studyMarkers = studyMarkers
    }
}

extension MediaFile {
    private enum CodingKeys: String, CodingKey {
        case id
        case originalFilename
        case storedFilename
        case fileExtension
        case contentTypeIdentifier
        case sha256
        case kind
        case title
        case artist
        case albumTitle
        case artworkData
        case duration
        case fileSize
        case importedAt
        case lastPlayedAt
        case playCount
        case isFavorite
        case isHiddenFromMemory
        case tagIDs
        case playbackPreference
        case studyMarkers
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        self.init(
            id: try container.decode(UUID.self, forKey: .id),
            originalFilename: try container.decode(String.self, forKey: .originalFilename),
            storedFilename: try container.decode(String.self, forKey: .storedFilename),
            fileExtension: try container.decode(String.self, forKey: .fileExtension),
            contentTypeIdentifier: try container.decode(String.self, forKey: .contentTypeIdentifier),
            sha256: try container.decodeIfPresent(String.self, forKey: .sha256),
            kind: try container.decode(MediaKind.self, forKey: .kind),
            title: try container.decode(String.self, forKey: .title),
            artist: try container.decodeIfPresent(String.self, forKey: .artist),
            albumTitle: try container.decodeIfPresent(String.self, forKey: .albumTitle),
            artworkData: try container.decodeIfPresent(Data.self, forKey: .artworkData),
            duration: try container.decodeIfPresent(TimeInterval.self, forKey: .duration) ?? 0,
            fileSize: try container.decodeIfPresent(Int64.self, forKey: .fileSize) ?? 0,
            importedAt: try container.decodeIfPresent(Date.self, forKey: .importedAt) ?? Date(),
            lastPlayedAt: try container.decodeIfPresent(Date.self, forKey: .lastPlayedAt),
            playCount: try container.decodeIfPresent(Int.self, forKey: .playCount) ?? 0,
            isFavorite: try container.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false,
            isHiddenFromMemory: try container.decodeIfPresent(Bool.self, forKey: .isHiddenFromMemory) ?? false,
            tagIDs: try container.decodeIfPresent([Tag.ID].self, forKey: .tagIDs) ?? [],
            playbackPreference: try container.decodeIfPresent(PlaybackPreference.self, forKey: .playbackPreference) ?? .fullMedia,
            studyMarkers: try container.decodeIfPresent([StudyMarker].self, forKey: .studyMarkers) ?? []
        )
    }
}

extension MediaFile {
    var displayTitle: String {
        let base = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? originalFilename : title
        
        let patterns = [
            "(?i)\\[official video\\]",
            "(?i)\\(official video\\)",
            "(?i)\\[official audio\\]",
            "(?i)\\(official audio\\)",
            "(?i)\\(lyric video\\)",
            "(?i)\\[lyric video\\]",
            "(?i)\\(lyrics\\)",
            "(?i)\\[lyrics\\]",
            "(?i)official music video",
            "(?i)official video",
            "(?i)official audio",
            "(?i)1080p",
            "(?i)4k",
            "(?i)HD"
        ]
        
        var cleanTitle = base
        for pattern in patterns {
            cleanTitle = cleanTitle.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
        }
        
        cleanTitle = cleanTitle.trimmingCharacters(in: CharacterSet(charactersIn: " -|"))
        let finalTitle = cleanTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        
        return finalTitle.isEmpty ? base : finalTitle
    }

    var displayArtist: String {
        guard let artist = artist?.trimmingCharacters(in: .whitespacesAndNewlines),
              !artist.isEmpty else {
            return "Unknown Artist"
        }

        return artist
    }

    var durationText: String {
        guard duration.isFinite, duration > 0 else { return "--:--" }
        let totalSeconds = Int(duration.rounded())
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }

        return String(format: "%d:%02d", minutes, seconds)
    }

    var isVideo: Bool {
        kind == .video
    }
}
