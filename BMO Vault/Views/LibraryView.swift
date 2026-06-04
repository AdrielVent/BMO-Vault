import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var viewModel: LibraryViewModel
    @EnvironmentObject private var playerViewModel: PlayerViewModel
    @State private var showingYouTubeSearch = false
    @AppStorage("showAddFilesButton") private var showAddFilesButton: Bool = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 18) {
                        BMOBezelView {
                            VStack(alignment: .leading, spacing: 14) {
                                HStack(alignment: .top) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text("BMO Vault")
                                            .font(.system(.largeTitle, design: .rounded, weight: .black))
                                        Text("\(viewModel.mediaFiles.count) files")
                                            .font(.headline)
                                            .foregroundStyle(BMOTheme.textSecondary)
                                    }

                                    var bmoState: BMOState {
                                        if viewModel.errorMessage != nil { return .error }
                                        if viewModel.isLoading { return .searching }
                                        if !viewModel.searchText.isEmpty { return .success }
                                        return .idle
                                    }
                                    
                                    BMOFaceView(state: bmoState)
                                }

                                WaveformView(isActive: playerViewModel.isPlaying && !playerViewModel.isAudioOnly)
                                    .frame(height: 54)
                            }
                        }
                        
                        // Header Search
                        HStack {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(BMOTheme.textSecondary)
                            TextField("Search Vault", text: $viewModel.searchText)
                                .foregroundColor(BMOTheme.textPrimary)
                        }
                        .padding(8)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(BMOTheme.radiusCard)
                        .padding(.horizontal, BMOTheme.spaceLg)
                        
                        if showAddFilesButton || viewModel.mediaFiles.isEmpty {
                            Button {
                                showingYouTubeSearch = true
                            } label: {
                                HStack {
                                    Image(systemName: "play.tv.fill")
                                    Text("Search YouTube")
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(BMOTheme.accentYellow)
                            .foregroundColor(BMOTheme.bgDark)
                            .padding(.horizontal, BMOTheme.spaceLg)
                        }
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .padding(.bottom, 18) // Add some bottom padding before the list items

                Section {
                    if viewModel.isLoading && viewModel.mediaFiles.isEmpty {
                        ProgressView()
                            .tint(BMOTheme.accentYellow)
                            .padding(.top, 50)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    } else if viewModel.filteredMediaFiles.isEmpty {
                        LibraryEmptyState()
                            .padding(.top, 50)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    } else {
                        ForEach(viewModel.filteredMediaFiles) { media in
                            Button {
                                playerViewModel.play(media: media, in: viewModel.filteredMediaFiles)
                            } label: {
                                MediaCardView(
                                    media: media,
                                    isCurrent: playerViewModel.currentMedia?.id == media.id,
                                    isPlaying: playerViewModel.currentMedia?.id == media.id && playerViewModel.isPlaying
                                )
                                .padding(.bottom, BMOTheme.spaceLg)
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    BMOSoundManager.shared.playDeleteHaptic()
                                    BMOSoundManager.shared.playSound(named: "it goes in my butt")
                                    Task {
                                        await viewModel.deleteMediaFile(media)
                                    }
                                } label: {
                                    Label("Delete", systemImage: "trash.fill")
                                }
                                .tint(Color.red)
                            }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(BMOTheme.bgDark.ignoresSafeArea())
            .refreshable {
                await viewModel.loadLibrary()
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showingYouTubeSearch) {
                YouTubeSearchView()
            }
            .overlay(alignment: .bottom) {
                if playerViewModel.currentMedia != nil {
                    MiniPlayerBar(
                        title: playerViewModel.title,
                        subtitle: playerViewModel.subtitle,
                        isPlaying: playerViewModel.isPlaying,
                        onPlayPause: playerViewModel.togglePlayPause
                    )
                    .padding(.horizontal, BMOTheme.spaceMd)
                    .padding(.bottom, BMOTheme.spaceMd)
                }
            }
        }
    }
}

private struct LibraryEmptyState: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "tray.and.arrow.down.fill")
                .font(.system(size: 38, weight: .bold))
                .foregroundStyle(BMOTheme.accentYellow)

            Text("Vault is Empty")
                .font(.headline)
                .foregroundColor(BMOTheme.textPrimary)

            Text("Tap the YouTube icon to download videos directly into your vault.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(BMOTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Color.white.opacity(0.05))
        .cornerRadius(BMOTheme.radiusCard)
        .padding(.horizontal, BMOTheme.spaceLg)
    }
}

#if DEBUG_PREVIEWS
#Preview {
    LibraryView()
        .environmentObject(LibraryViewModel())
        .environmentObject(PlayerViewModel())
}
#endif

// MARK: - YouTube SearchView

struct YouTubeSearchView: View {
    @EnvironmentObject private var viewModel: YouTubeViewModel
    @EnvironmentObject private var authService: YouTubeAuthService
    @Environment(\.dismiss) private var dismiss
    @State private var showSubscriptions = false
    @State private var subscriptionResults: [YouTubeSearchResult] = []
    @State private var isLoadingSubscriptions = false
    @State private var subscriptionError: String?
    @State private var trendingFetchAttempted = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !showSubscriptions {
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(BMOTheme.textSecondary)
                        TextField("Search YouTube...", text: $viewModel.searchQuery)
                            .foregroundColor(BMOTheme.textPrimary)
                            .onSubmit { viewModel.performSearch() }
                            .submitLabel(.search)

                        if !viewModel.searchQuery.isEmpty {
                            Button {
                                viewModel.searchQuery = ""
                                viewModel.searchResults = []
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(BMOTheme.textSecondary)
                            }
                        }
                    }
                    .padding(10)
                    .background(Color.white.opacity(0.1))
                    .cornerRadius(BMOTheme.radiusCard)
                    .padding()
                }

                Picker("Mode", selection: $showSubscriptions) {
                    Text("Search / Feed").tag(false)
                    Text("BMO's Memory").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.bottom, 8)

                if showSubscriptions {
                    bmoMemoryTab
                } else {
                    searchFeedTab
                }
            }
            .background(BMOTheme.bgDark.ignoresSafeArea())
            .navigationTitle("BMO-Tube")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(BMOTheme.bgDark, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundColor(BMOTheme.accentYellow)
                }
                if authService.isAuthenticated {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Logout") {
                            authService.logout()
                            subscriptionResults = []
                            viewModel.searchResults = []
                        }
                        .foregroundColor(BMOTheme.textSecondary)
                    }
                }
            }
            .overlay(alignment: .top) {
                let pendingCount = viewModel.downloadStates.values.filter {
                    if case .pending = $0 { return true }
                    if case .transferring = $0 { return true }
                    return false
                }.count
                if pendingCount > 0 {
                    HStack(spacing: 8) {
                        ProgressView().tint(BMOTheme.accentYellow).scaleEffect(0.8)
                        Text("\(pendingCount) download\(pendingCount == 1 ? "" : "s") in progress")
                            .font(.caption.bold())
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial)
                    .cornerRadius(20)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .animation(.spring(), value: pendingCount)
                }
            }
            .task {
                if viewModel.trendingResults.isEmpty && !trendingFetchAttempted {
                    trendingFetchAttempted = true
                    await viewModel.fetchTrending()
                }
            }
        }
    }

    // MARK: - Search / Feed Tab
    @ViewBuilder
    private var searchFeedTab: some View {
        if viewModel.isSearching {
            Spacer()
            ProgressView().tint(BMOTheme.surfaceTeal)
            Spacer()
        } else if let error = viewModel.error {
            Spacer()
            VStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.largeTitle)
                    .foregroundColor(.red)
                Text("Search Error")
                    .font(.headline)
                    .foregroundColor(.white)
                Text(error.localizedDescription)
                    .font(.caption)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
            }
            .padding()
            Spacer()
        } else if !viewModel.searchResults.isEmpty {
            List(viewModel.searchResults) { video in
                YouTubeVideoRow(video: video, viewModel: viewModel)
                    .listRowBackground(Color.clear)
                    .listRowSeparatorTint(Color.white.opacity(0.1))
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if !viewModel.recentSearches.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("BMO's Memory Cache")
                                    .font(.headline)
                                    .foregroundColor(BMOTheme.accentYellow)
                                Spacer()
                                Button("Clear") { viewModel.clearRecentSearches() }
                                    .font(.caption)
                                    .foregroundColor(BMOTheme.textSecondary)
                            }
                            .padding(.horizontal)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack {
                                    ForEach(viewModel.recentSearches, id: \.self) { search in
                                        Button {
                                            viewModel.searchQuery = search
                                            viewModel.performSearch()
                                        } label: {
                                            Text(search)
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 6)
                                                .background(Color.white.opacity(0.1))
                                                .foregroundColor(.white)
                                                .cornerRadius(16)
                                        }
                                    }
                                }
                                .padding(.horizontal)
                            }
                        }
                        .padding(.top)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Trending on BMO-Tube")
                            .font(.headline)
                            .foregroundColor(BMOTheme.surfaceTeal)
                            .padding(.horizontal)

                        if viewModel.trendingResults.isEmpty {
                            HStack {
                                Spacer()
                                VStack(spacing: 12) {
                                    ProgressView().tint(BMOTheme.surfaceTeal)
                                    Text("Loading trending…")
                                        .font(.caption)
                                        .foregroundColor(BMOTheme.textSecondary)
                                }
                                .padding(.top, 20)
                                Spacer()
                            }
                        } else {
                            ForEach(viewModel.trendingResults) { video in
                                YouTubeVideoRow(video: video, viewModel: viewModel)
                                    .padding(.horizontal)
                                    .padding(.vertical, 4)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - BMO's Memory Tab (subscriptions / liked — NO broken download buttons)
    @ViewBuilder
    private var bmoMemoryTab: some View {
        if !authService.isAuthenticated {
            Spacer()
            VStack(spacing: 16) {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 60))
                    .foregroundColor(BMOTheme.surfaceTeal)
                Text("Connect BMO to YouTube!")
                    .font(.title2).bold()
                    .foregroundColor(BMOTheme.textPrimary)
                Text("BMO is ready to access your memories via BMOConfig.")
                    .foregroundColor(BMOTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                if authService.isAuthenticating {
                    ProgressView().tint(BMOTheme.surfaceTeal)
                } else {
                    Button("Login with Google") {
                        Task {
                            do {
                                try await authService.login()
                                await loadLikedVideos()
                            } catch {
                                subscriptionError = error.localizedDescription
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(BMOTheme.surfaceTeal)
                    .foregroundColor(.black)
                    .cornerRadius(8)
                    .fontWeight(.bold)
                }
            }
            .padding()
            Spacer()
        } else if isLoadingSubscriptions {
            Spacer()
            ProgressView().tint(BMOTheme.surfaceTeal)
            Spacer()
        } else if subscriptionResults.isEmpty {
            Spacer()
            VStack(spacing: 20) {
                if let err = subscriptionError {
                    Text(err)
                        .foregroundColor(.red).font(.caption)
                        .multilineTextAlignment(.center).padding(.horizontal)
                }
                Button("Load Liked Videos") {
                    Task { await loadLikedVideos() }
                }
                .foregroundColor(BMOTheme.surfaceTeal).font(.headline)
                Button("Load Subscriptions") {
                    Task { await loadSubscriptions() }
                }
                .foregroundColor(BMOTheme.accentYellow).font(.headline)
            }
            Spacer()
        } else {
            List(subscriptionResults) { item in
                BMOMemoryRow(video: item, viewModel: viewModel)
                    .listRowBackground(Color.clear)
                    .listRowSeparatorTint(Color.white.opacity(0.1))
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    if !subscriptionResults.isEmpty {
                        Button {
                            for item in subscriptionResults {
                                viewModel.download(video: item)
                            }
                        } label: {
                            HStack {
                                Image(systemName: "square.and.arrow.down.on.square.fill")
                                Text("Batch Download All")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(BMOTheme.accentYellow)
                        .foregroundColor(.black)
                        .padding(.horizontal)
                    }
                    
                    HStack(spacing: 20) {
                        Button("♥ Liked") {
                            Task { await loadLikedVideos() }
                        }
                        .foregroundColor(BMOTheme.surfaceTeal).font(.caption.bold())
                        Button("📡 Subscriptions") {
                            Task { await loadSubscriptions() }
                        }
                        .foregroundColor(BMOTheme.accentYellow).font(.caption.bold())
                    }
                }
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(.ultraThinMaterial)
            }
        }
    }

    private func loadLikedVideos() async {
        isLoadingSubscriptions = true; subscriptionError = nil
        do {
            subscriptionResults = try await authService.fetchLikedVideos()
        } catch YouTubeAuthError.tokenExpired {
            // Auth service already called logout() — UI will flip back to login screen
            subscriptionError = nil
        } catch YouTubeAuthError.userCancelled {
            subscriptionError = nil
        } catch {
            subscriptionError = error.localizedDescription
        }
        isLoadingSubscriptions = false
    }

    private func loadSubscriptions() async {
        isLoadingSubscriptions = true; subscriptionError = nil
        do {
            subscriptionResults = try await authService.fetchSubscriptions()
        } catch YouTubeAuthError.tokenExpired {
            subscriptionError = nil
        } catch YouTubeAuthError.userCancelled {
            subscriptionError = nil
        } catch {
            subscriptionError = error.localizedDescription
        }
        isLoadingSubscriptions = false
    }
}

// MARK: - BMO Memory Row (channels/liked — no download button)
struct BMOMemoryRow: View {
    let video: YouTubeSearchResult
    @ObservedObject var viewModel: YouTubeViewModel

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: video.thumbnailUrl) { phase in
                switch phase {
                case .empty: Color.white.opacity(0.1)
                case .success(let image): image.resizable().aspectRatio(contentMode: .fill)
                case .failure:
                    Color.white.opacity(0.15)
                        .overlay(Image(systemName: "person.crop.circle")
                            .foregroundColor(.white.opacity(0.5)))
                @unknown default: EmptyView()
                }
            }
            .frame(width: 52, height: 52)
            .clipShape(Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(BMOTheme.textPrimary).lineLimit(1)
                Text(video.channelTitle)
                    .font(.caption)
                    .foregroundColor(BMOTheme.textSecondary).lineLimit(1)
            }
            Spacer()
            
            if !video.id.hasPrefix("UC") {
                let state = viewModel.downloadStates[video.id]
                DownloadCheckpointHUD(state: state) { viewModel.download(video: video) }
            }
            
            // Subscriptions use channelId (starts with "UC"); liked videos use 11-char videoId
            Image(systemName: video.id.hasPrefix("UC") ? "checkmark.seal.fill" : "heart.fill")
                .foregroundColor(video.id.hasPrefix("UC") ? BMOTheme.surfaceTeal : BMOTheme.accentYellow)
                .font(.title3)
        }
        .padding(.vertical, 4)
    }
}

struct YouTubeVideoRow: View {
    let video: YouTubeSearchResult
    @ObservedObject var viewModel: YouTubeViewModel

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: video.thumbnailUrl) { phase in
                switch phase {
                case .empty: Color.white.opacity(0.1)
                case .success(let image): image.resizable().aspectRatio(contentMode: .fill)
                case .failure:
                    Color.white.opacity(0.1)
                        .overlay(Image(systemName: "photo").foregroundColor(.white))
                @unknown default: EmptyView()
                }
            }
            .frame(width: 120, height: 68)
            .cornerRadius(BMOTheme.spaceMd)
            .clipped()

            VStack(alignment: .leading, spacing: BMOTheme.spaceSm) {
                Text(video.title)
                    .font(.subheadline).fontWeight(.medium)
                    .lineLimit(2).foregroundColor(BMOTheme.textPrimary)
                Text(video.channelTitle)
                    .font(.caption).foregroundColor(BMOTheme.textSecondary).lineLimit(1)
            }
            Spacer()
            let state = viewModel.downloadStates[video.id]
            DownloadCheckpointHUD(state: state) { viewModel.download(video: video) }
        }
        .padding(.vertical, BMOTheme.spaceSm)
    }
}

struct DownloadCheckpointHUD: View {
    let state: DownloadState?
    let onDownload: () -> Void

    var body: some View {
        Group {
            switch state {
            case .none:
                Button(action: onDownload) {
                    Image(systemName: "icloud.and.arrow.down")
                        .font(.title3).foregroundColor(BMOTheme.surfaceTeal)
                }
            case .pending:
                ProgressView().tint(BMOTheme.surfaceTeal)
            case .transferring(let progress):
                CircularProgressView(progress: progress).frame(width: 30, height: 30)
            case .validated, .stored:
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2).foregroundColor(BMOTheme.accentYellow)
            case .error:
                Button(action: onDownload) {
                    Image(systemName: "arrow.counterclockwise.circle.fill")
                        .font(.title3).foregroundColor(.orange)
                }
            }
        }
        .frame(width: 44, height: 44)
    }
}

struct CircularProgressView: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle().stroke(lineWidth: 3).opacity(0.3).foregroundColor(BMOTheme.surfaceTeal)
            Circle()
                .trim(from: 0.0, to: CGFloat(min(progress, 1.0)))
                .stroke(style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                .foregroundColor(BMOTheme.surfaceTeal)
                .rotationEffect(.degrees(270))
                .animation(.linear, value: progress)
        }
    }
}
