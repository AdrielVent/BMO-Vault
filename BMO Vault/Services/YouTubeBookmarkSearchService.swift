import Foundation

struct YouTubeBookmarkSearchResult: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let channelTitle: String
    let publishedAt: Date?

    var watchURL: URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "www.youtube.com"
        components.path = "/watch"
        components.queryItems = [URLQueryItem(name: "v", value: id)]
        return components.url ?? URL(fileURLWithPath: "/")
    }
}

struct YouTubeBookmarkSearchPage: Sendable {
    let results: [YouTubeBookmarkSearchResult]
    let nextPageToken: String?
}

enum YouTubeBookmarkSearchError: LocalizedError, Sendable {
    case missingAPIKey
    case missingQuery
    case invalidRequest
    case requestFailed(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Add a YouTube Data API key first."
        case .missingQuery:
            return "Enter something to search."
        case .invalidRequest:
            return "The YouTube search request could not be created."
        case .requestFailed(let message):
            return message
        }
    }
}

actor YouTubeBookmarkSearchService {
    static let shared = YouTubeBookmarkSearchService()

    private let session: URLSession
    private let decoder: JSONDecoder

    init(session: URLSession = .shared) {
        self.session = session
        self.decoder = JSONDecoder()
    }

    func search(query: String, apiKey: String, pageToken: String? = nil) async throws -> YouTubeBookmarkSearchPage {
        // COMPLIANCE: Official YouTube Data API metadata search only.
        // Results are saved as Open Online bookmarks and play only outside BMO Vault.
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAPIKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedAPIKey.isEmpty else {
            throw YouTubeBookmarkSearchError.missingAPIKey
        }

        guard !trimmedQuery.isEmpty else {
            throw YouTubeBookmarkSearchError.missingQuery
        }

        guard var components = URLComponents(string: "https://www.googleapis.com/youtube/v3/search") else {
            throw YouTubeBookmarkSearchError.invalidRequest
        }

        var queryItems = [
            URLQueryItem(name: "part", value: "snippet"),
            URLQueryItem(name: "type", value: "video"),
            URLQueryItem(name: "videoEmbeddable", value: "true"),
            URLQueryItem(name: "safeSearch", value: "strict"),
            URLQueryItem(name: "maxResults", value: "10"),
            URLQueryItem(name: "q", value: trimmedQuery),
            URLQueryItem(name: "key", value: trimmedAPIKey)
        ]

        if let pageToken, !pageToken.isEmpty {
            queryItems.append(URLQueryItem(name: "pageToken", value: pageToken))
        }

        components.queryItems = queryItems

        guard let url = components.url else {
            throw YouTubeBookmarkSearchError.invalidRequest
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 12

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw YouTubeBookmarkSearchError.requestFailed("YouTube search returned an invalid response.")
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            if let apiError = try? decoder.decode(YouTubeErrorResponse.self, from: data),
               let message = apiError.error.message {
                throw YouTubeBookmarkSearchError.requestFailed(message)
            }

            throw YouTubeBookmarkSearchError.requestFailed("YouTube search failed with status \(httpResponse.statusCode).")
        }

        let responseBody = try decoder.decode(YouTubeSearchResponse.self, from: data)
        let formatter = ISO8601DateFormatter()

        let results = responseBody.items.compactMap { item -> YouTubeBookmarkSearchResult? in
            guard let videoID = item.id.videoId else { return nil }

            return YouTubeBookmarkSearchResult(
                id: videoID,
                title: item.snippet.title.bmoDecodedSearchTitle,
                channelTitle: item.snippet.channelTitle.bmoDecodedSearchTitle,
                publishedAt: formatter.date(from: item.snippet.publishedAt)
            )
        }

        return YouTubeBookmarkSearchPage(
            results: results,
            nextPageToken: responseBody.nextPageToken
        )
    }
}

private struct YouTubeSearchResponse: Decodable {
    var nextPageToken: String?
    var items: [YouTubeSearchItem]
}

private struct YouTubeSearchItem: Decodable {
    var id: YouTubeVideoID
    var snippet: YouTubeSnippet
}

private struct YouTubeVideoID: Decodable {
    var videoId: String?
}

private struct YouTubeSnippet: Decodable {
    var publishedAt: String
    var title: String
    var channelTitle: String
}

private struct YouTubeErrorResponse: Decodable {
    var error: YouTubeAPIError
}

private struct YouTubeAPIError: Decodable {
    var message: String?
}

private extension String {
    var bmoDecodedSearchTitle: String {
        var value = self
        let replacements = [
            "&amp;": "&",
            "&quot;": "\"",
            "&#39;": "'",
            "&lt;": "<",
            "&gt;": ">"
        ]

        for (entity, character) in replacements {
            value = value.replacingOccurrences(of: entity, with: character)
        }

        return value
    }
}
