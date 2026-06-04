// ─────────────────────────────────────────
// FILE: BMO Vault/Models/URLBookmark.swift
// TARGET: Both
// ─────────────────────────────────────────

import Foundation

struct URLBookmark: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var url: String
    var title: String
    var thumbnailData: Data?
    var notes: String
    var tags: [String]
    var dateAdded: Date
    private var mustOpenOnlineStorage: Bool

    // COMPLIANCE: mustOpenOnline is always true for URL bookmarks.
    // URL bookmarks open in Safari/official apps. They are never played inline.
    var mustOpenOnline: Bool {
        get { true }
        set { mustOpenOnlineStorage = true }
    }

    init(
        id: UUID = UUID(),
        url: String,
        title: String,
        thumbnailData: Data? = nil,
        notes: String = "",
        tags: [String] = [],
        dateAdded: Date = Date(),
        mustOpenOnline: Bool = true
    ) {
        self.id = id
        self.url = url
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Web Bookmark" : title
        self.thumbnailData = thumbnailData
        self.notes = notes
        self.tags = tags
        self.dateAdded = dateAdded
        self.mustOpenOnlineStorage = true
    }

    init(
        id: UUID = UUID(),
        title: String,
        url: URL,
        thumbnailData: Data? = nil,
        notes: String = "",
        tags: [String] = [],
        dateAdded: Date = Date(),
        mustOpenOnline: Bool = true
    ) {
        self.init(
            id: id,
            url: url.absoluteString,
            title: title,
            thumbnailData: thumbnailData,
            notes: notes,
            tags: tags,
            dateAdded: dateAdded,
            mustOpenOnline: mustOpenOnline
        )
    }

    var resolvedURL: URL? {
        // COMPLIANCE: URL bookmarks only. This resolves the original URL for external opening.
        URL(string: url)
    }

    var host: String {
        // COMPLIANCE: URL bookmarks only. Host display is metadata only.
        resolvedURL?.host(percentEncoded: false) ?? resolvedURL?.host ?? "Web"
    }

    enum ProviderHint: String, Codable, CaseIterable, Hashable, Sendable {
        case web
        case youtube
        case vimeo
        case unknown
    }

    var providerHint: ProviderHint {
        // COMPLIANCE: URL bookmarks only. Provider detection labels bookmarks.
        let host = host.lowercased()

        if host.contains("youtube.com") || host.contains("youtu.be") {
            return .youtube
        }

        if host.contains("vimeo.com") {
            return .vimeo
        }

        return host == "Web" ? .unknown : .web
    }
}

extension URLBookmark {
    private enum CodingKeys: String, CodingKey {
        case id
        case url
        case title
        case thumbnailData
        case notes
        case tags
        case dateAdded
        case mustOpenOnline

        // Legacy Phase 1-4 fields retained for migration from existing on-device JSON.
        case createdAt
        case thumbnailURL
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        url = try container.decode(String.self, forKey: .url)
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? "Web Bookmark"
        thumbnailData = try container.decodeIfPresent(Data.self, forKey: .thumbnailData)
        notes = try container.decodeIfPresent(String.self, forKey: .notes) ?? ""
        tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        dateAdded = try container.decodeIfPresent(Date.self, forKey: .dateAdded)
            ?? container.decodeIfPresent(Date.self, forKey: .createdAt)
            ?? Date()

        mustOpenOnlineStorage = true
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        try container.encode(id, forKey: .id)
        try container.encode(url, forKey: .url)
        try container.encode(title, forKey: .title)
        try container.encodeIfPresent(thumbnailData, forKey: .thumbnailData)
        try container.encode(notes, forKey: .notes)
        try container.encode(tags, forKey: .tags)
        try container.encode(dateAdded, forKey: .dateAdded)
        try container.encode(true, forKey: .mustOpenOnline)
    }
}
