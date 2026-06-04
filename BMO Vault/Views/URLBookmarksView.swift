import SwiftUI
import UIKit

struct URLBookmarksView: View {
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var viewModel: LibraryViewModel
    @AppStorage("youtubeDataAPIKey") private var youtubeDataAPIKey = ""
    @State private var youtubeDirectInput = ""
    @State private var youtubeQuery = ""
    @State private var youtubeResults: [YouTubeBookmarkSearchResult] = []
    @State private var youtubeNextPageToken: String?
    @State private var youtubeSearchError: String?
    @State private var savedResultID: YouTubeBookmarkSearchResult.ID?
    @State private var isSearchingYouTube = false

    var body: some View {
        List {
            youtubeSearchSection

            if viewModel.urlBookmarks.isEmpty {
                Text("No bookmarks")
            } else {
                ForEach(viewModel.urlBookmarks) { bookmark in
                    Button {
                        openBookmark(bookmark)
                    } label: {
                        HStack(spacing: 12) {
                            bookmarkThumbnail(bookmark)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(bookmark.title)
                                    .font(.headline)
                                    .foregroundStyle(Color.bmoCream)
                                    .lineLimit(1)

                                Text(bookmark.host)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.bmoCream.opacity(0.68))

                                Label("Open Online", systemImage: "safari.fill")
                                    .font(.caption.weight(.black))
                                    .foregroundStyle(Color.bmoActionBlue)
                            }

                            Spacer()

                            Image(systemName: "arrow.up.forward")
                                .font(.headline.weight(.black))
                                .foregroundStyle(Color.bmoCream.opacity(0.72))
                        }
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.bmoPanel)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) {
            Color.clear.frame(height: 84)
        }
        .background(Color.bmoDeepBackground.ignoresSafeArea())
        .navigationTitle("Bookmarks")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.bmoDeepBackground, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }

    private var youtubeSearchSection: some View {
        Section("YouTube Search") {
            TextField("Paste YouTube link or video ID", text: $youtubeDirectInput)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit {
                    Task {
                        await saveDirectYouTubeBookmark()
                    }
                }

            Button {
                Task {
                    await saveDirectYouTubeBookmark()
                }
            } label: {
                Label("Save Link Or ID", systemImage: "bookmark.fill")
            }
            .font(.headline.weight(.bold))

            SecureField("YouTube Data API key", text: $youtubeDataAPIKey)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            TextField("Search videos", text: $youtubeQuery)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit {
                    Task {
                        await searchYouTube(reset: true)
                    }
                }

            HStack(spacing: 12) {
                Button {
                    Task {
                        await searchYouTube(reset: true)
                    }
                } label: {
                    Label("Search", systemImage: "magnifyingglass")
                }
                .disabled(isSearchingYouTube)

                if youtubeNextPageToken != nil {
                    Button {
                        Task {
                            await searchYouTube(reset: false)
                        }
                    } label: {
                        Label("More", systemImage: "chevron.down.circle.fill")
                    }
                    .disabled(isSearchingYouTube)
                }
            }
            .font(.headline.weight(.bold))

            Text("Search uses the official YouTube Data API. Results save as Open Online bookmarks.")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.bmoCream.opacity(0.7))

            if isSearchingYouTube {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(Color.bmoYellow)
                    Text("Searching")
                }
            }

            if let youtubeSearchError {
                Label(youtubeSearchError, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.bmoYellow)
                    .font(.footnote.weight(.semibold))
            }

            ForEach(youtubeResults) { result in
                YouTubeResultRow(
                    result: result,
                    isSaved: savedResultID == result.id || viewModel.urlBookmarks.contains { $0.url == result.watchURL.absoluteString }
                ) {
                    Task {
                        await saveYouTubeResult(result)
                    }
                }
            }
        }
        .listRowBackground(Color.bmoPanel)
    }

    private func openBookmark(_ bookmark: URLBookmark) {
        // COMPLIANCE: URL bookmarks only. Remote media is never handled in BMO Vault.
        guard bookmark.mustOpenOnline, let url = bookmark.resolvedURL else { return }
        openURL(url)
    }

    private func searchYouTube(reset: Bool) async {
        // COMPLIANCE: Official YouTube Data API metadata search only.
        let pageToken = reset ? nil : youtubeNextPageToken
        isSearchingYouTube = true
        youtubeSearchError = nil

        do {
            let page = try await YouTubeBookmarkSearchService.shared.search(
                query: youtubeQuery,
                apiKey: youtubeDataAPIKey,
                pageToken: pageToken
            )

            if reset {
                youtubeResults = page.results
            } else {
                youtubeResults.append(contentsOf: page.results)
            }

            youtubeNextPageToken = page.nextPageToken
        } catch {
            youtubeSearchError = error.localizedDescription
        }

        isSearchingYouTube = false
    }

    private func saveDirectYouTubeBookmark() async {
        // COMPLIANCE: YouTube links are saved as Open Online bookmarks only.
        guard let url = makeYouTubeWatchURL(from: youtubeDirectInput) else {
            youtubeSearchError = "Paste a valid YouTube link or 11-character video ID."
            return
        }

        do {
            _ = try await URLBookmarkService.shared.saveBookmark(
                url: url,
                title: "YouTube Bookmark",
                notes: "Saved from pasted YouTube link."
            )
            youtubeDirectInput = ""
            youtubeSearchError = nil
            await viewModel.loadLibrary()
        } catch {
            youtubeSearchError = error.localizedDescription
        }
    }

    private func saveYouTubeResult(_ result: YouTubeBookmarkSearchResult) async {
        // COMPLIANCE: YouTube results are saved as Open Online bookmarks only.
        do {
            _ = try await URLBookmarkService.shared.saveBookmark(
                url: result.watchURL,
                title: result.title,
                notes: "Saved from YouTube search."
            )
            savedResultID = result.id
            youtubeSearchError = nil
            await viewModel.loadLibrary()
        } catch {
            youtubeSearchError = error.localizedDescription
        }
    }

    private func makeYouTubeWatchURL(from value: String) -> URL? {
        let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)

        func isValidVideoID(_ s: String) -> Bool {
            guard s.count == 11 else { return false }
            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
            return s.unicodeScalars.allSatisfy { allowed.contains($0) }
        }

        // Bare 11-char video ID
        if isValidVideoID(trimmedValue) {
            return URL(string: "https://www.youtube.com/watch?v=\(trimmedValue)")
        }

        guard let url = URL(string: trimmedValue) else { return nil }
        let host = (url.host ?? "").lowercased()

        if host.contains("youtu.be") {
            let candidate = url.pathComponents.dropFirst().first ?? ""
            guard isValidVideoID(candidate) else { return nil }
            return URL(string: "https://www.youtube.com/watch?v=\(candidate)")
        }

        if host.contains("youtube.com") {
            if let watchID = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first(where: { $0.name == "v" })?
                .value, isValidVideoID(watchID) {
                return URL(string: "https://www.youtube.com/watch?v=\(watchID)")
            }

            let components = url.pathComponents
            if let embedIndex = components.firstIndex(of: "embed"),
               components.indices.contains(embedIndex + 1) {
                let candidate = components[embedIndex + 1]
                guard isValidVideoID(candidate) else { return nil }
                return URL(string: "https://www.youtube.com/watch?v=\(candidate)")
            }
        }

        return nil
    }

    @ViewBuilder
    private func bookmarkThumbnail(_ bookmark: URLBookmark) -> some View {
        if let thumbnailData = bookmark.thumbnailData,
           let image = UIImage(data: thumbnailData) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else {
            Image(systemName: "safari.fill")
                .font(.system(size: 22, weight: .black))
                .frame(width: 52, height: 52)
                .background(Color.bmoYellow, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .foregroundStyle(.black)
        }
    }
}

private struct YouTubeResultRow: View {
    let result: YouTubeBookmarkSearchResult
    let isSaved: Bool
    let onSave: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "play.rectangle.fill")
                .font(.system(size: 24, weight: .black))
                .frame(width: 52, height: 52)
                .background(Color.bmoActionBlue, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .foregroundStyle(.black)

            VStack(alignment: .leading, spacing: 5) {
                Text(result.title)
                    .font(.subheadline.weight(.black))
                    .foregroundStyle(Color.bmoCream)
                    .lineLimit(2)

                Text(result.channelTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.bmoCream.opacity(0.68))

                Label("Open Online", systemImage: "safari.fill")
                    .font(.caption.weight(.black))
                    .foregroundStyle(Color.bmoActionBlue)
            }

            Spacer(minLength: 8)

            Button(action: onSave) {
                Image(systemName: isSaved ? "checkmark.circle.fill" : "bookmark.fill")
                    .font(.title3.weight(.black))
            }
            .buttonStyle(.plain)
            .foregroundStyle(isSaved ? Color.bmoGreenButton : Color.bmoYellow)
            .accessibilityLabel(isSaved ? "Saved" : "Save Open Online bookmark")
        }
    }
}

#if DEBUG_PREVIEWS
#Preview {
    NavigationStack {
        URLBookmarksView()
            .environmentObject(LibraryViewModel())
    }
}

#endif
