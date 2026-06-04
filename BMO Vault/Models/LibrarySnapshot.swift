import Foundation

struct LibrarySnapshot: Codable, Equatable, Sendable {
    var schemaVersion: Int
    var mediaFiles: [MediaFile]
    var playlists: [Playlist]
    var tags: [Tag]
    var urlBookmarks: [URLBookmark]
    var updatedAt: Date

    init(
        schemaVersion: Int = 1,
        mediaFiles: [MediaFile] = [],
        playlists: [Playlist] = [],
        tags: [Tag] = [],
        urlBookmarks: [URLBookmark] = [],
        updatedAt: Date = Date()
    ) {
        self.schemaVersion = schemaVersion
        self.mediaFiles = mediaFiles
        self.playlists = playlists
        self.tags = tags
        self.urlBookmarks = urlBookmarks
        self.updatedAt = updatedAt
    }

    static let empty = LibrarySnapshot()
}
