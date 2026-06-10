import ActivityKit
import Combine
import Foundation
import UIKit
@preconcurrency import YouTubeKit

enum LibraryFilter: String, CaseIterable, Identifiable {
    case all
    case favorites
    case recent

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all:
            return "All"
        case .favorites:
            return "Favorites"
        case .recent:
            return "Recent"
        }
    }

    var systemImage: String {
        switch self {
        case .all:
            return "music.note.list"
        case .favorites:
            return "heart.fill"
        case .recent:
            return "clock.fill"
        }
    }

    var sectionTitle: String {
        switch self {
        case .all:
            return "Local Files"
        case .favorites:
            return "Favorites"
        case .recent:
            return "Recently Played"
        }
    }
}

@MainActor
final class LibraryViewModel: ObservableObject {
    @Published var mediaFiles: [MediaFile] = []
    @Published var playlists: [Playlist] = []
    @Published var tags: [Tag] = []
    @Published var urlBookmarks: [URLBookmark] = []
    @Published var searchText = ""
    @Published var selectedFilter: LibraryFilter = .all
    @Published private(set) var isLoading = false
    @Published private(set) var isImporting = false
    @Published var lastImportReport: MediaImportReport?
    @Published var errorMessage: String?

    @Published private(set) var filteredMediaFiles: [MediaFile] = []
    private var cancellables = Set<AnyCancellable>()

    private let mediaLibrary: MediaLibrary

    init(mediaLibrary: MediaLibrary = .shared) {
        self.mediaLibrary = mediaLibrary
        setupSearchPipeline()
        Task {
            await loadLibrary()
        }
    }

    private func setupSearchPipeline() {
        $searchText
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .removeDuplicates()
            .combineLatest($mediaFiles, $selectedFilter, $tags)
            .receive(on: RunLoop.main)
            .map { query, files, filter, tags -> [MediaFile] in
                var shelfFiles: [MediaFile]
                switch filter {
                case .all:
                    shelfFiles = files
                case .favorites:
                    shelfFiles = files.filter(\.isFavorite)
                case .recent:
                    shelfFiles = files
                        .filter { $0.lastPlayedAt != nil }
                        .sorted { ($0.lastPlayedAt ?? .distantPast) > ($1.lastPlayedAt ?? .distantPast) }
                }

                let cleanQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cleanQuery.isEmpty else { return shelfFiles }

                let lowerQuery = cleanQuery.lowercased()
                let tagNamesByID = Dictionary(uniqueKeysWithValues: tags.map { ($0.id, $0.name.lowercased()) })

                return shelfFiles.filter { media in
                    if media.displayTitle.lowercased().contains(lowerQuery) { return true }
                    if media.displayArtist.lowercased().contains(lowerQuery) { return true }
                    if media.originalFilename.lowercased().contains(lowerQuery) { return true }
                    if media.tagIDs.compactMap({ tagNamesByID[$0] }).contains(where: { $0.contains(lowerQuery) }) { return true }
                    return false
                }
            }
            .sink { [weak self] files in
                self?.filteredMediaFiles = files
            }
            .store(in: &cancellables)
    }

    var favorites: [MediaFile] {
        mediaFiles.filter(\.isFavorite)
    }

    var recentlyPlayed: [MediaFile] {
        mediaFiles
            .filter { $0.lastPlayedAt != nil }
            .sorted { ($0.lastPlayedAt ?? .distantPast) > ($1.lastPlayedAt ?? .distantPast) }
    }

    func loadLibrary() async {
        isLoading = true

        do {
            let snapshot = try await mediaLibrary.loadSnapshot()
            mediaFiles = snapshot.mediaFiles
            playlists = snapshot.playlists
            tags = snapshot.tags
            urlBookmarks = snapshot.urlBookmarks
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    func importFiles(from urls: [URL], artist: String? = nil, artworkData: Data? = nil) {
        guard !urls.isEmpty else {
            lastImportReport = MediaImportReport()
            return
        }

        let accessedURLs = urls.filter { $0.startAccessingSecurityScopedResource() }

        Task {
            isImporting = true
            let report = await mediaLibrary.importMedia(from: urls)
            
            for url in accessedURLs {
                url.stopAccessingSecurityScopedResource()
            }
            
            if let artist = artist {
                for imported in report.imported {
                    do {
                        _ = try await mediaLibrary.updateMediaMetadata(
                            id: imported.id,
                            title: nil,
                            artist: artist,
                            albumTitle: nil,
                            artworkData: artworkData
                        )
                    } catch {
                        print("Failed to apply artist metadata: \(error)")
                    }
                }
            }
            
            lastImportReport = report
            await loadLibrary()
            isImporting = false
        }
    }

    func recordImportFailure(_ error: Error) {
        lastImportReport = MediaImportReport(
            failures: [
                MediaImportFailure(sourceName: "File Picker", reason: error.localizedDescription)
            ]
        )
    }

    func playlistCountText(for playlist: Playlist) -> String {
        "\(playlist.mediaIDs.count) \(playlist.mediaIDs.count == 1 ? "item" : "items")"
    }

    func mediaFiles(for playlist: Playlist) -> [MediaFile] {
        playlist.mediaIDs.compactMap { mediaID in
            mediaFiles.first { $0.id == mediaID }
        }
    }

    func mediaFiles(for tag: Tag) -> [MediaFile] {
        mediaFiles.filter { $0.tagIDs.contains(tag.id) }
    }

    func availableMediaFiles(for playlist: Playlist) -> [MediaFile] {
        mediaFiles.filter { !playlist.mediaIDs.contains($0.id) }
    }

    func tagCountText(for tag: Tag) -> String {
        let count = mediaFiles(for: tag).count
        return "\(count) \(count == 1 ? "track" : "tracks")"
    }

    func toggleFavorite(_ media: MediaFile) async {
        let newValue = !media.isFavorite
        replaceMedia(media.id) { $0.isFavorite = newValue }

        do {
            let updatedMedia = try await mediaLibrary.setFavorite(newValue, for: media.id)
            replaceMedia(updatedMedia)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            await loadLibrary()
        }
    }

    func createPlaylist(named name: String) async {
        do {
            _ = try await mediaLibrary.createPlaylist(named: name)
            await loadLibrary()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func renamePlaylist(_ playlist: Playlist, name: String) async {
        do {
            _ = try await mediaLibrary.renamePlaylist(playlist.id, name: name, description: playlist.description)
            await loadLibrary()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deletePlaylist(_ playlist: Playlist) async {
        do {
            try await mediaLibrary.deletePlaylist(playlist.id)
            await loadLibrary()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Cache Management
    func calculateCacheSize() -> Int64 {
        mediaFiles.reduce(0) { $0 + $1.fileSize }
    }
    
    func pruneCacheIfNeeded(maxBytes: Int64) async {
        let currentSize = calculateCacheSize()
        guard currentSize > maxBytes else { return }
        
        // Sort files by importedAt (oldest first), exclude favorites
        let filesToConsider = mediaFiles
            .filter { !$0.isFavorite }
            .sorted { $0.importedAt < $1.importedAt }
            
        var sizeToFree = currentSize - maxBytes
        var filesToDelete: [MediaFile] = []
        
        for file in filesToConsider {
            if sizeToFree <= 0 { break }
            filesToDelete.append(file)
            sizeToFree -= file.fileSize
        }
        
        for file in filesToDelete {
            await deleteMediaFile(file)
        }
    }

    func deleteMediaFile(_ media: MediaFile) async {
        await deleteLocalMedia(media.id)
    }

    func deleteLocalMedia(_ mediaID: UUID) async {
        do {
            try await mediaLibrary.deleteMediaFile(mediaID, removeLocalFile: true)
            await loadLibrary()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeFromMemory(_ mediaID: UUID) async {
        do {
            _ = try await mediaLibrary.setHiddenFromMemory(true, for: mediaID)
            await loadLibrary()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func formatDrive() async {
        for media in mediaFiles {
            do {
                try await mediaLibrary.deleteMediaFile(media.id, removeLocalFile: true)
            } catch {
                print("Failed to delete \(media.displayTitle): \(error)")
            }
        }
        await loadLibrary()
    }

    func addMedia(_ media: MediaFile, to playlist: Playlist) async {
        do {
            _ = try await mediaLibrary.addMedia(media.id, to: playlist.id)
            await loadLibrary()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeMedia(_ media: MediaFile, from playlist: Playlist) async {
        do {
            _ = try await mediaLibrary.removeMedia(media.id, from: playlist.id)
            await loadLibrary()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func createTag(named name: String, colorHex: String) async {
        do {
            _ = try await mediaLibrary.createTag(named: name, colorHex: colorHex)
            await loadLibrary()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteTag(_ tag: Tag) async {
        do {
            try await mediaLibrary.deleteTag(tag.id)
            await loadLibrary()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func setTag(_ tag: Tag, isAssigned: Bool, for media: MediaFile) async {
        do {
            let updatedMedia = try await mediaLibrary.setTag(tag.id, isAssigned: isAssigned, for: media.id)
            replaceMedia(updatedMedia)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            await loadLibrary()
        }
    }

    func isTag(_ tag: Tag, assignedTo media: MediaFile) -> Bool {
        media.tagIDs.contains(tag.id)
    }

    private func replaceMedia(_ updatedMedia: MediaFile) {
        guard let index = mediaFiles.firstIndex(where: { $0.id == updatedMedia.id }) else { return }
        mediaFiles[index] = updatedMedia
    }

    private func replaceMedia(_ mediaID: MediaFile.ID, mutation: (inout MediaFile) -> Void) {
        guard let index = mediaFiles.firstIndex(where: { $0.id == mediaID }) else { return }
        mutation(&mediaFiles[index])
    }
}

// MARK: - YouTube Integration

enum DownloadState: Equatable {
    case pending
    case transferring(progress: Double)
    case validated
    case stored(localURL: URL)
    case error(message: String)
}

struct YouTubeSearchResult: Identifiable, Hashable {
    let id: String
    let title: String
    let channelTitle: String
    let thumbnailUrl: URL?
    var durationDisplay: String?
}

@MainActor
final class YouTubeSearchService: ObservableObject {
    // API configuration now loads dynamically from BMOConfig
    private var apiKey: String { BMOConfig.youtubeAPIKey }
    
    @Published var results: [YouTubeSearchResult] = []
    @Published var trendingResults: [YouTubeSearchResult] = []
    @Published var recentSearches: [String] = []
    @Published var isSearching: Bool = false
    @Published var error: Error?
    
    init() {
        if let savedSearches = UserDefaults.standard.stringArray(forKey: "bmo_recent_searches") {
            self.recentSearches = savedSearches
        }
    }
    
    func addRecentSearch(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        
        recentSearches.removeAll { $0.lowercased() == trimmed.lowercased() }
        recentSearches.insert(trimmed, at: 0)
        
        if recentSearches.count > 10 {
            recentSearches = Array(recentSearches.prefix(10))
        }
        
        UserDefaults.standard.set(recentSearches, forKey: "bmo_recent_searches")
    }
    
    func clearRecentSearches() {
        recentSearches.removeAll()
        UserDefaults.standard.removeObject(forKey: "bmo_recent_searches")
    }
    
    func fetchTrending() async {
        isSearching = true
        error = nil
        
        do {
            var components = URLComponents(string: "https://www.googleapis.com/youtube/v3/videos")!
            components.queryItems = [
                URLQueryItem(name: "part", value: "snippet"),
                URLQueryItem(name: "chart", value: "mostPopular"),
                URLQueryItem(name: "regionCode", value: "US"),
                URLQueryItem(name: "key", value: apiKey),
                URLQueryItem(name: "maxResults", value: "20")
            ]
            
            guard let url = components.url else { throw URLError(.badURL) }
            
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            
            struct YouTubeResponse: Codable {
                struct Item: Codable {
                    let id: String
                    let snippet: Snippet
                    
                    struct Snippet: Codable {
                        let title: String
                        let channelTitle: String
                        let thumbnails: Thumbnails
                        
                        struct Thumbnails: Codable {
                            let maxres: Thumbnail?
                            let standard: Thumbnail?
                            let high: Thumbnail?
                            let medium: Thumbnail?
                            let `default`: Thumbnail?
                            
                            struct Thumbnail: Codable {
                                let url: String
                            }
                        }
                    }
                }
                let items: [Item]
            }
            
            let decodedResponse = try JSONDecoder().decode(YouTubeResponse.self, from: data)
            let rawResults = decodedResponse.items.map { item in
                YouTubeSearchResult(
                    id: item.id,
                    title: item.snippet.title,
                    channelTitle: item.snippet.channelTitle,
                    thumbnailUrl: URL(string: item.snippet.thumbnails.maxres?.url ?? item.snippet.thumbnails.high?.url ?? item.snippet.thumbnails.medium?.url ?? item.snippet.thumbnails.default?.url ?? ""),
                    durationDisplay: nil
                )
            }
            
            let ids = rawResults.map { $0.id }
            let durations = try? await fetchDurations(for: ids)
            
            self.trendingResults = rawResults.map { res in
                var finalRes = res
                finalRes.durationDisplay = durations?[res.id]
                return finalRes
            }
        } catch {
            self.error = error
        }
        isSearching = false
    }
    
    func search(query: String) async {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else {
            results = []
            return
        }
        
        // Save the recent search query locally
        addRecentSearch(query)
        
        isSearching = true
        error = nil
        
        do {
            var components = URLComponents(string: "https://www.googleapis.com/youtube/v3/search")!
            components.queryItems = [
                URLQueryItem(name: "part", value: "snippet"),
                URLQueryItem(name: "q", value: query),
                URLQueryItem(name: "type", value: "video"),
                URLQueryItem(name: "key", value: apiKey),
                URLQueryItem(name: "maxResults", value: "20")
            ]
            
            guard let url = components.url else {
                throw URLError(.badURL)
            }
            
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw URLError(.badServerResponse)
            }
            
            if httpResponse.statusCode != 200 {
                print("YouTube API Error: Status \(httpResponse.statusCode)")
                throw URLError(.badServerResponse)
            }
            
            let decoder = JSONDecoder()
            let searchResponse = try decoder.decode(YouTubeSearchAPIResponse.self, from: data)
            
            let rawResults: [YouTubeSearchResult] = searchResponse.items.compactMap { item in
                guard let videoId = item.id.videoId else { return nil }
                let urlString = item.snippet.thumbnails.maxres?.url ??
                                item.snippet.thumbnails.high?.url ??
                                item.snippet.thumbnails.medium?.url ??
                                item.snippet.thumbnails.default?.url ?? ""
                return YouTubeSearchResult(
                    id: videoId,
                    title: item.snippet.title.decodingHTMLEntities(),
                    channelTitle: item.snippet.channelTitle,
                    thumbnailUrl: URL(string: urlString),
                    durationDisplay: nil
                )
            }
            
            let ids = rawResults.map { $0.id }
            let durations = try? await fetchDurations(for: ids)
            
            self.results = rawResults.map { res in
                var finalRes = res
                finalRes.durationDisplay = durations?[res.id]
                return finalRes
            }
        } catch {
            self.error = error
            print("YouTube Search Error: \(error.localizedDescription)")
        }
        
        isSearching = false
    }
    
    private func fetchDurations(for videoIds: [String]) async throws -> [String: String] {
        guard !videoIds.isEmpty else { return [:] }
        let idsString = videoIds.joined(separator: ",")
        var components = URLComponents(string: "https://www.googleapis.com/youtube/v3/videos")!
        components.queryItems = [
            URLQueryItem(name: "part", value: "contentDetails"),
            URLQueryItem(name: "id", value: idsString),
            URLQueryItem(name: "key", value: apiKey)
        ]
        
        guard let url = components.url else { throw URLError(.badURL) }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        
        let decoder = JSONDecoder()
        let detailsResponse = try decoder.decode(YouTubeVideoDetailsResponse.self, from: data)
        
        var durations: [String: String] = [:]
        for item in detailsResponse.items {
            if let duration = item.contentDetails?.duration {
                durations[item.id] = duration.parseISO8601Duration()
            }
        }
        return durations
    }
}

// MARK: - API Models
private struct YouTubeVideoDetailsResponse: Decodable {
    let items: [YouTubeVideoItem]
}

private struct YouTubeVideoItem: Decodable {
    let id: String
    let contentDetails: YouTubeContentDetails?
}

private struct YouTubeContentDetails: Decodable {
    let duration: String?
}

private struct YouTubeSearchAPIResponse: Decodable {
    let items: [YouTubeSearchItem]
}

private struct YouTubeSearchItem: Decodable {
    let id: YouTubeVideoID
    let snippet: YouTubeSnippet
}

private struct YouTubeVideoID: Decodable {
    let videoId: String?
}

private struct YouTubeSnippet: Decodable {
    let title: String
    let channelTitle: String
    let thumbnails: YouTubeThumbnails
}

private struct YouTubeThumbnails: Decodable {
    let maxres: YouTubeThumbnail?
    let standard: YouTubeThumbnail?
    let high: YouTubeThumbnail?
    let medium: YouTubeThumbnail?
    let `default`: YouTubeThumbnail?
}

private struct YouTubeThumbnail: Decodable {
    let url: String
}

extension String {
    func decodingHTMLEntities() -> String {
        return self.replacingOccurrences(of: "&amp;", with: "&")
                   .replacingOccurrences(of: "&quot;", with: "\"")
                   .replacingOccurrences(of: "&#39;", with: "'")
                   .replacingOccurrences(of: "&lt;", with: "<")
                   .replacingOccurrences(of: "&gt;", with: ">")
    }
    
    func parseISO8601Duration() -> String {
        var duration = self
        guard duration.hasPrefix("PT") else { return "" }
        duration.removeFirst(2)
        
        var hours = 0
        var minutes = 0
        var seconds = 0
        
        func extractValue(followedBy char: Character) -> Int {
            guard let range = duration.firstIndex(of: char) else { return 0 }
            let val = Int(duration[..<range]) ?? 0
            duration.removeSubrange(...range)
            return val
        }
        
        hours = extractValue(followedBy: "H")
        minutes = extractValue(followedBy: "M")
        seconds = extractValue(followedBy: "S")
        
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%d:%02d", minutes, seconds)
        }
    }
}

@MainActor
final class YouTubeViewModel: NSObject, ObservableObject, URLSessionDownloadDelegate {
    @Published var searchQuery = ""
    @Published var searchResults: [YouTubeSearchResult] = []
    @Published var isSearching = false
    @Published var downloadStates: [String: DownloadState] = [:]
    @Published var error: Error?
    
    // Derived properties from search service
    var recentSearches: [String] {
        searchService.recentSearches
    }
    
    var trendingResults: [YouTubeSearchResult] {
        searchService.trendingResults
    }
    
    private let searchService = YouTubeSearchService()
    let libraryViewModel: LibraryViewModel
    
    private var session: URLSession!
    private var activeTasks: [URLSessionTask: YouTubeSearchResult] = [:]
    private var cancellables = Set<AnyCancellable>()
    
    weak var appDelegate: AppDelegate?
    
    init(libraryViewModel: LibraryViewModel) {
        self.libraryViewModel = libraryViewModel
        super.init()
        
        searchService.$results
            .receive(on: DispatchQueue.main)
            .sink { [weak self] results in
                self?.searchResults = results
            }
            .store(in: &cancellables)
            
        searchService.$isSearching
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isSearching in
                self?.isSearching = isSearching
            }
            .store(in: &cancellables)
            
        searchService.$error
            .receive(on: DispatchQueue.main)
            .sink { [weak self] error in
                self?.error = error
            }
            .store(in: &cancellables)
            
        searchService.$trendingResults
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
            
        searchService.$recentSearches
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
        
        let config = URLSessionConfiguration.background(withIdentifier: "com.goldengoalsoccer.bmovault.downloads")
        config.sessionSendsLaunchEvents = true
        self.session = URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }
    
    func performSearch() {
        Task {
            await searchService.search(query: searchQuery)
        }
    }
    
    func fetchTrending() async {
        await searchService.fetchTrending()
    }
    
    func clearRecentSearches() {
        searchService.clearRecentSearches()
    }
    
    func download(video: YouTubeSearchResult) {
        guard downloadStates[video.id] == nil else { return } // Already downloading
        
        downloadStates[video.id] = .pending
        Task {
            do {
                let ytVideo = YouTube(videoID: video.id)
                let streams = try await ytVideo.streams
                
                let stream = streams
                    .filterVideoAndAudio()
                    .filter { $0.isNativelyPlayable }
                    .highestResolutionStream() ?? 
                    streams.filterAudioOnly().filter { $0.isNativelyPlayable }.first ??
                    streams.filterVideoAndAudio().first ??
                    streams.first
                
                guard let streamUrl = stream?.url else {
                    throw URLError(.badURL)
                }
                
                startDownload(url: streamUrl, video: video)
                
            } catch {
                print("Extraction failed: \(error)")
                self.error = error
                downloadStates[video.id] = .error(message: error.localizedDescription)
            }
        }
    }
    
    private func startDownload(url: URL, video: YouTubeSearchResult) {
        downloadStates[video.id] = .transferring(progress: 0.01)
        let task = session.downloadTask(with: url)
        activeTasks[task] = video
        task.resume()
    }
    
    // MARK: - URLSessionDownloadDelegate
    
    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.moveItem(at: location, to: tempURL)
        
        Task { @MainActor in
            guard let video = self.activeTasks[downloadTask] else { return }
            self.activeTasks.removeValue(forKey: downloadTask)
            
            // Clean filename
            let safeTitle = video.title.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
            let destinationURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(safeTitle).mp4")
            
            do {
                if FileManager.default.fileExists(atPath: destinationURL.path) {
                    try FileManager.default.removeItem(at: destinationURL)
                }
                try FileManager.default.moveItem(at: tempURL, to: destinationURL)
                self.downloadStates[video.id] = .stored(localURL: destinationURL)
                
                // Import into library seamlessly!
                var thumbnailData: Data? = nil
                
                // Try alternate YouTube thumbnail qualities to avoid black boxes
                let qualities = ["maxresdefault.jpg", "hqdefault.jpg", "mqdefault.jpg", "default.jpg"]
                for quality in qualities {
                    guard let url = URL(string: "https://i.ytimg.com/vi/\(video.id)/\(quality)") else { continue }
                    do {
                        let (data, response) = try await URLSession.shared.data(from: url)
                        if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                            // Check if it's the known 120x90 black box/placeholder (usually ~1KB)
                            if data.count > 1500 {
                                thumbnailData = data
                                break
                            }
                        }
                    } catch {
                        continue
                    }
                }
                
                // Fallback to whatever URL was in the search result if the above fails
                if thumbnailData == nil, let thumbnailUrl = video.thumbnailUrl {
                    do {
                        let (data, _) = try await URLSession.shared.data(from: thumbnailUrl)
                        if data.count > 1500 { thumbnailData = data }
                    } catch {
                        print("Failed to download fallback thumbnail: \(error)")
                    }
                }
                
                self.libraryViewModel.importFiles(from: [destinationURL], artist: video.channelTitle, artworkData: thumbnailData)
            } catch {
                print("Failed to prepare downloaded file: \(error)")
                self.downloadStates[video.id] = .error(message: error.localizedDescription)
            }
        }
    }
    
    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        let fraction = totalBytesExpectedToWrite > 0 ? Double(totalBytesWritten) / Double(totalBytesExpectedToWrite) : 0
        Task { @MainActor in
            guard let video = self.activeTasks[downloadTask] else { return }
            
            if case .stored = self.downloadStates[video.id] {
                // Ignore if it's already complete
            } else {
                self.downloadStates[video.id] = .transferring(progress: max(0.01, fraction))
            }
        }
    }
    
    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        Task { @MainActor in
            if let video = self.activeTasks[task] {
                self.activeTasks.removeValue(forKey: task)
                if let error = error {
                    print("Download error: \(error)")
                    self.downloadStates[video.id] = .error(message: error.localizedDescription)
                } else if case .stored = self.downloadStates[video.id] {
                    // Success already handled
                } else {
                    self.downloadStates[video.id] = .validated
                }
            }
        }
    }
    
    nonisolated func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        Task { @MainActor in
            self.appDelegate?.backgroundSessionCompletionHandler?()
            self.appDelegate?.backgroundSessionCompletionHandler = nil
        }
    }
}

import AuthenticationServices
import Foundation

enum YouTubeAuthError: LocalizedError {
    case userCancelled
    case invalidResponse
    case invalidToken
    case tokenExpired
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .userCancelled:
            return "Login was cancelled."
        case .invalidResponse:
            return "YouTube returned an unexpected response. Please try again."
        case .invalidToken, .tokenExpired:
            return "Your session has expired. Please log in again."
        case .networkError(let e):
            return "Network error: \(e.localizedDescription)"
        }
    }
}

@MainActor
final class YouTubeAuthService: ObservableObject {
    @Published var isAuthenticated: Bool = false
    @Published var isAuthenticating: Bool = false

    private var accessToken: String?
    private var tokenExpiryDate: Date?

    // The Client ID is now read directly from BMOConfig.
    private var clientID: String { BMOConfig.youtubeClientID }

    var redirectURI: String {
        let trimmed = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        let reversed = trimmed.split(separator: ".").reversed().joined(separator: ".")
        return "\(reversed):/oauth2redirect"
    }

    /// True only if we have a non-expired token
    private var hasValidToken: Bool {
        guard accessToken != nil else { return false }
        if let expiry = tokenExpiryDate {
            return Date() < expiry.addingTimeInterval(-60) // 60s safety margin
        }
        return true // no expiry recorded → assume valid until proven otherwise
    }

    init() {
        // Load persisted token + expiry
        if let token = UserDefaults.standard.string(forKey: "bmo_yt_access_token") {
            self.accessToken = token
            if let expiry = UserDefaults.standard.object(forKey: "bmo_yt_token_expiry") as? Date {
                self.tokenExpiryDate = expiry
                // Only mark as authenticated if token hasn't expired
                self.isAuthenticated = Date() < expiry.addingTimeInterval(-60)
            } else {
                // No expiry stored (old save) — mark authenticated; a 401 will auto-logout
                self.isAuthenticated = true
            }
        }
    }

    func login() async throws {
        let trimmedClientID = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedClientID.isEmpty else { return }

        isAuthenticating = true
        defer { isAuthenticating = false }

        let scope = "https://www.googleapis.com/auth/youtube.readonly"
        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: trimmedClientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: scope),
            URLQueryItem(name: "access_type", value: "online"),
        ]

        guard let authURL = components.url,
              let scheme = redirectURI.components(separatedBy: ":").first else {
            throw YouTubeAuthError.invalidResponse
        }

        let code: String = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: authURL, callbackURLScheme: scheme) { callbackURL, error in
                if let error = error {
                    if let authError = error as? ASWebAuthenticationSessionError,
                       authError.code == .canceledLogin {
                        continuation.resume(throwing: YouTubeAuthError.userCancelled)
                    } else {
                        continuation.resume(throwing: YouTubeAuthError.networkError(error))
                    }
                    return
                }
                guard let callbackURL = callbackURL,
                      let comps = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false),
                      let code = comps.queryItems?.first(where: { $0.name == "code" })?.value else {
                    continuation.resume(throwing: YouTubeAuthError.invalidResponse)
                    return
                }
                continuation.resume(returning: code)
            }
            session.presentationContextProvider = AuthContextProvider.shared
            session.start()
        }

        try await exchangeCodeForToken(code: code)
    }

    func logout() {
        accessToken = nil
        tokenExpiryDate = nil
        isAuthenticated = false
        UserDefaults.standard.removeObject(forKey: "bmo_yt_access_token")
        UserDefaults.standard.removeObject(forKey: "bmo_yt_token_expiry")
    }

    private func exchangeCodeForToken(code: String) async throws {
        let tokenURL = URL(string: "https://oauth2.googleapis.com/token")!
        var request = URLRequest(url: tokenURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let trimmedClientID = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = "client_id=\(trimmedClientID)&code=\(code)&grant_type=authorization_code&redirect_uri=\(redirectURI)"
        request.httpBody = body.data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw YouTubeAuthError.invalidResponse
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let token = json["access_token"] as? String else {
            throw YouTubeAuthError.invalidToken
        }

        self.accessToken = token
        self.isAuthenticated = true

        // Store expiry (default 3600s if not provided)
        let expiresIn = json["expires_in"] as? TimeInterval ?? 3600
        let expiry = Date().addingTimeInterval(expiresIn)
        self.tokenExpiryDate = expiry

        UserDefaults.standard.set(token, forKey: "bmo_yt_access_token")
        UserDefaults.standard.set(expiry, forKey: "bmo_yt_token_expiry")
    }

    /// Perform an authenticated GET. On 401, auto-logouts and throws .tokenExpired.
    private func authenticatedGet(urlString: String) async throws -> Data {
        guard let token = accessToken else { throw YouTubeAuthError.invalidToken }

        var request = URLRequest(url: URL(string: urlString)!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw YouTubeAuthError.invalidResponse }

        if http.statusCode == 401 {
            // Token expired — clear auth state so UI goes back to login screen
            logout()
            throw YouTubeAuthError.tokenExpired
        }

        guard http.statusCode == 200 else { throw YouTubeAuthError.invalidResponse }
        return data
    }

    func fetchSubscriptions() async throws -> [YouTubeSearchResult] {
        let data = try await authenticatedGet(
            urlString: "https://www.googleapis.com/youtube/v3/subscriptions?part=snippet&mine=true&maxResults=50"
        )

        struct SubscriptionResponse: Decodable {
            struct Item: Decodable {
                struct Snippet: Decodable {
                    let title: String
                    let resourceId: ResourceId
                    let thumbnails: Thumbnails
                    struct ResourceId: Decodable { let channelId: String }
                    struct Thumbnails: Decodable {
                        let `default`: Thumb?
                        let medium: Thumb?
                        struct Thumb: Decodable { let url: String }
                    }
                }
                let snippet: Snippet
            }
            let items: [Item]
        }

        let subResponse = try JSONDecoder().decode(SubscriptionResponse.self, from: data)
        return subResponse.items.map { item in
            YouTubeSearchResult(
                id: item.snippet.resourceId.channelId,
                title: item.snippet.title,
                channelTitle: item.snippet.title,
                thumbnailUrl: URL(string: item.snippet.thumbnails.medium?.url
                    ?? item.snippet.thumbnails.default?.url ?? "")
            )
        }
    }

    func fetchLikedVideos() async throws -> [YouTubeSearchResult] {
        let data = try await authenticatedGet(
            urlString: "https://www.googleapis.com/youtube/v3/videos?part=snippet&myRating=like&maxResults=50"
        )

        struct Response: Decodable {
            struct Item: Decodable {
                let id: String
                struct Snippet: Decodable {
                    let title: String
                    let channelTitle: String
                    let categoryId: String?
                    let tags: [String]?
                    let thumbnails: Thumbnails
                    struct Thumbnails: Decodable {
                        let medium: Thumb?
                        let `default`: Thumb?
                        struct Thumb: Decodable { let url: String }
                    }
                }
                let snippet: Snippet
            }
            let items: [Item]
        }

        let decoded = try JSONDecoder().decode(Response.self, from: data)
        
        let musicKeywords = ["music", "official video", "audio", "track", "lyrics", "remix", "topic", "song", "album", "cover", "slowed", "instrumental", "type beat", "prod.", "lofi", "chill", "ost"]
        
        let filteredItems = decoded.items.filter { item in
            // Always allow official music category
            if item.snippet.categoryId == "10" { return true }
            
            // Check title and tags for music hints
            let lowerTitle = item.snippet.title.lowercased()
            let lowerTags = (item.snippet.tags ?? []).map { $0.lowercased() }
            
            let hasMusicKeyword = musicKeywords.contains { kw in
                lowerTitle.contains(kw) || lowerTags.contains { tag in tag.contains(kw) }
            }
            
            return hasMusicKeyword
        }
        
        return filteredItems.map { item in
            YouTubeSearchResult(
                id: item.id,
                title: item.snippet.title,
                channelTitle: item.snippet.channelTitle,
                thumbnailUrl: URL(string: item.snippet.thumbnails.medium?.url
                    ?? item.snippet.thumbnails.default?.url ?? "")
            )
        }
    }
}

// Helper context provider for ASWebAuthenticationSession
final class AuthContextProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = AuthContextProvider()

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        return UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow } ?? ASPresentationAnchor()
    }
}
