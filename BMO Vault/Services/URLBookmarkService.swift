import Foundation

final class URLBookmarkService: Sendable {
    static let shared = URLBookmarkService()

    private init() {}

    @discardableResult
    func saveBookmark(
        url: URL,
        title: String? = nil,
        notes: String = "",
        thumbnailData: Data? = nil
    ) async throws -> URLBookmark {
        // COMPLIANCE: URL bookmarks only. Remote media is never handled in BMO Vault.
        let bookmark = makeBookmark(
            url: url,
            title: title,
            notes: notes,
            thumbnailData: thumbnailData
        )

        return try await MediaLibrary.shared.saveURLBookmark(bookmark)
    }

    func makeBookmark(url: URL, title: String? = nil, notes: String = "") -> URLBookmark {
        // COMPLIANCE: URL bookmarks only. Remote media is never handled in BMO Vault.
        return makeBookmark(url: url, title: title, notes: notes, thumbnailData: nil)
    }

    func makeBookmark(
        url: URL,
        title: String? = nil,
        notes: String = "",
        thumbnailData: Data? = nil
    ) -> URLBookmark {
        // COMPLIANCE: URL bookmarks only. Remote media is never handled in BMO Vault.
        URLBookmark(
            title: title?.isEmpty == false ? title! : url.host(percentEncoded: false) ?? "Web Bookmark",
            url: url,
            thumbnailData: thumbnailData,
            notes: notes
        )
    }

    private func providerHint(for url: URL) -> URLBookmark.ProviderHint {
        // COMPLIANCE: URL bookmarks only. Remote media is never handled in BMO Vault.
        let host = (url.host(percentEncoded: false) ?? url.host ?? "").lowercased()

        if host.contains("youtube.com") || host.contains("youtu.be") {
            return .youtube
        }

        if host.contains("vimeo.com") {
            return .vimeo
        }

        return host.isEmpty ? .unknown : .web
    }
}
