import SwiftUI

struct LibraryView: View {
    @Environment(LibraryViewModel.self) private var viewModel
    @Environment(PlayerViewModel.self) private var playerViewModel
    @Environment(CartridgeStore.self) private var cartridgeStore
    @Environment(\.openURL) private var openURL
    @State private var showingYouTubeSearch = false
    @AppStorage("showAddFilesButton") private var showAddFilesButton: Bool = false

    private var recentlyAddedItems: [MediaFile] {
        let files: [MediaFile] = viewModel.mediaFiles
        return Array(files.sorted(by: { (a: MediaFile, b: MediaFile) in
            a.importedAt > b.importedAt
        }).prefix(5))
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Top Identity Card
                    BMOBezelView {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("BMO Vault")
                                        .font(.system(.largeTitle, design: .rounded, weight: .black))
                                    Text("\(viewModel.mediaFiles.count) files In Memory")
                                        .font(.headline)
                                        .foregroundStyle(BMOTheme.textSecondary)
                                }

                                Spacer()
                                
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
                    .padding(.horizontal, BMOTheme.spaceLg)
                    
                    // Search Vault
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(BMOTheme.textSecondary)
                        TextField("Search Vault", text: $viewModel.searchText)
                            .foregroundColor(BMOTheme.textPrimary)
                    }
                    .padding(12)
                    .bmoCard(cornerRadius: BMOTheme.radiusCard)
                    .padding(.horizontal, BMOTheme.spaceLg)
                    
                    // Main Action — themed YouTube shelf button
                    YouTubeShelfButton {
                        showingYouTubeSearch = true
                    }
                    .padding(.horizontal, BMOTheme.spaceLg)

                    if viewModel.isLoading && viewModel.mediaFiles.isEmpty {
                        ProgressView()
                            .tint(BMOTheme.accentYellow)
                            .padding(.top, 50)
                    } else if viewModel.filteredMediaFiles.isEmpty && viewModel.searchText.isEmpty {
                        EmptyStateView(
                            icon: "tray.and.arrow.down.fill",
                            title: "Vault is Empty",
                            message: "Pick files from Files. BMO copies them into your private vault."
                        )
                    } else {
                        // Smart Shelves
                        if viewModel.searchText.isEmpty {
                            
                            // Continue Listening Shelf
                            if !viewModel.mediaFiles.isEmpty {
                                LibraryShelf(title: "Continue Listening", items: Array(viewModel.mediaFiles.prefix(3)), playerViewModel: playerViewModel)
                            }
                            
                            // Recommended Shelf
                            if viewModel.mediaFiles.count > 3 {
                                LibraryShelf(title: "Recommended For You", items: Array(viewModel.mediaFiles.dropFirst(3).prefix(4)), playerViewModel: playerViewModel)
                            }
                            
                            // Quick Cartridges Shelf
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text("Quick Cartridges")
                                        .font(.title3.weight(.bold))
                                    Spacer()
                                    Button("View All") {
                                        // Routes through the app's deep-link handler,
                                        // which switches RootTabView to the Cartridges tab.
                                        if let url = URL(string: "bmovault://music") {
                                            openURL(url)
                                        }
                                    }
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(BMOTheme.surfaceTeal)
                                }
                                .padding(.horizontal, BMOTheme.spaceLg)
                                
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 16) {
                                        ForEach(cartridgeStore.cartridges.prefix(4)) { cartridge in
                                            NavigationLink(destination: CartridgeDetailView(cartridge: cartridge)) {
                                                QuickCartridgeCard(title: cartridge.name, icon: cartridge.systemIcon, color: BMOTheme.surfaceTeal, items: cartridge.mediaIDs.count)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.horizontal, BMOTheme.spaceLg)
                                }
                            }
                            
                            // Recently Added Shelf
                            LibraryShelf(title: "Recently Added", items: recentlyAddedItems, playerViewModel: playerViewModel)
                            
                        } else {
                            // Search Results List
                            VStack(spacing: 16) {
                                ForEach(viewModel.filteredMediaFiles) { media in
                                    Button {
                                        playerViewModel.play(media: media, in: viewModel.filteredMediaFiles)
                                    } label: {
                                        MediaCardView(
                                            media: media,
                                            isCurrent: playerViewModel.currentMedia?.id == media.id,
                                            isPlaying: playerViewModel.currentMedia?.id == media.id && playerViewModel.isPlaying
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.horizontal, BMOTheme.spaceLg)
                                }
                            }
                        }
                    }
                    
                    Spacer(minLength: 100)
                }
                .padding(.vertical, 24)
            }
            .scrollContentBackground(.hidden)
            .bmoBackground()
            .refreshable {
                await viewModel.loadLibrary()
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showingYouTubeSearch) {
                YouTubeSearchView()
            }
        }
    }
}

private struct LibraryShelf: View {
    let title: String
    let items: [MediaFile]
    @Bindable var playerViewModel: PlayerViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title)
                    .font(.title3.weight(.bold))
                Spacer()
                NavigationLink(destination: AllMediaView()) {
                    Text("View All")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(BMOTheme.surfaceTeal)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                        .contentShape(Rectangle())
                }
                .opacity(1.0)
            }
            .padding(.horizontal, BMOTheme.spaceLg)
                
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    ForEach(items) { media in
                        Button {
                            playerViewModel.play(media: media, in: items)
                        } label: {
                            ShelfItemCard(media: media)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BMOTheme.spaceLg)
            }
        }
    }
}

private struct ShelfItemCard: View {
    let media: MediaFile
    @State private var artworkImage: UIImage? = nil
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                if let image = artworkImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 140, height: 140)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                } else {
                    BMOFaceFallbackView(isVideo: media.isVideo)
                        .frame(width: 140, height: 140)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .task(id: media.id) {
                artworkImage = await ArtworkCache.shared.imageAsync(for: media, maxPixelSize: 256)
            }
            .onAppear {
                if media.artworkData != nil {
                    if let cached = ArtworkCache.shared.cachedImage(for: media.id.uuidString, maxPixelSize: 256) {
                        self.artworkImage = cached
                    }
                }
            }
            
            Text(media.title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(BMOTheme.textPrimary)
                .lineLimit(2)
                .frame(width: 140, alignment: .leading)
        }
    }
}

/// Theme-skinned "Search YouTube" action:
/// Classic — matte accent container; Void — layered charcoal;
/// Aero — glossy clear capsule with a glowing red neon YouTube glyph.
private struct YouTubeShelfButton: View {
    @AppStorage("bmoTheme") private var themeRaw: String = "Classic BMO"
    let action: () -> Void

    var body: some View {
        let mode = BMOThemeMode.from(themeRaw)

        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: "play.rectangle.fill")
                    .foregroundStyle(glyphColor(for: mode))
                    .shadow(
                        color: mode == .aero ? Color.red.opacity(0.85) : .clear,
                        radius: mode == .aero ? 8 : 0
                    )
                Text("Search YouTube")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(labelColor(for: mode))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(container(for: mode))
        }
        .buttonStyle(.plain)
        .animation(BMOTheme.themeTransition, value: themeRaw)
    }

    private func glyphColor(for mode: BMOThemeMode) -> Color {
        switch mode {
        case .classic: return BMOTheme.accentYellow
        case .darkVoid: return .white
        case .aero: return .red
        }
    }

    private func labelColor(for mode: BMOThemeMode) -> Color {
        switch mode {
        case .classic: return .bmoCream
        case .darkVoid: return .white
        case .aero: return BMOTheme.textPrimary
        }
    }

    @ViewBuilder
    private func container(for mode: BMOThemeMode) -> some View {
        switch mode {
        case .classic:
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(BMOTheme.cardSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.black.opacity(0.45), lineWidth: 2)
                )
        case .darkVoid:
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(bmoHex: "#16161A"))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.07), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.4), radius: 8, y: 4)
        case .aero:
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule(style: .continuous)
                        .fill(BMOTheme.aeroShineGradient)
                        .allowsHitTesting(false)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.65), lineWidth: 1.2)
                )
        }
    }
}

private struct QuickCartridgeCard: View {
    let title: String
    let icon: String
    let color: Color
    let items: Int
    
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 32))
                .foregroundColor(color)
            
            VStack(spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(BMOTheme.textPrimary)
                Text("\(items) items")
                    .font(.caption2)
                    .foregroundColor(BMOTheme.textSecondary)
            }
        }
        .frame(width: 100, height: 110)
        .bmoCard(cornerRadius: 16)
    }
}

#if DEBUG_PREVIEWS
#Preview {
    LibraryView()
        .environment(LibraryViewModel())
        .environment(PlayerViewModel())
}
#endif

// MARK: - YouTube SearchView

struct YouTubeSearchView: View {
    @Environment(YouTubeViewModel.self) private var viewModel
    @Environment(YouTubeAuthService.self) private var authService
    @Environment(LibraryViewModel.self) private var libraryViewModel
    @Environment(PlayerViewModel.self) private var playerViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var activeTab: BMOTubeTab = .search
    @State private var subscriptionResults: [YouTubeSearchResult] = []
    @State private var isLoadingSubscriptions = false
    @State private var subscriptionError: String?
    @State private var trendingFetchAttempted = false

    enum BMOTubeTab {
        case search, memory, history, recommended
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        NavigationStack {
            VStack(spacing: 0) {
                // Search bar — only visible on Search tab
                if activeTab == .search {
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
                    .background(Color.white.opacity(0.15))
                    .cornerRadius(BMOTheme.radiusCard)
                    .padding()
                }

                Picker("Mode", selection: $activeTab) {
                    Text("Search").tag(BMOTubeTab.search)
                    Text("Memory").tag(BMOTubeTab.memory)
                    Text("History").tag(BMOTubeTab.history)
                    Text("Recommended").tag(BMOTubeTab.recommended)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.bottom, 8)

                switch activeTab {
                case .search:
                    searchFeedTab
                case .memory:
                    bmoMemoryTab
                case .history:
                    historyTab
                case .recommended:
                    recommendedTab
                }
            }
            .bmoBackground()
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

    // MARK: - History Tab
    @ViewBuilder
    private var historyTab: some View {
        let recentlyPlayed = libraryViewModel.recentlyPlayed
        if recentlyPlayed.isEmpty {
            Spacer()
            VStack(spacing: 16) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 52))
                    .foregroundStyle(BMOTheme.surfaceTeal)
                Text("No History Yet")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(BMOTheme.textPrimary)
                Text("Play some videos and they'll appear here.")
                    .font(.subheadline)
                    .foregroundStyle(BMOTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
            Spacer()
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Text("Recently Played")
                        .font(.headline)
                        .foregroundColor(BMOTheme.accentYellow)
                        .padding(.horizontal)
                        .padding(.vertical, 12)

                    ForEach(recentlyPlayed.prefix(30)) { media in
                        Button {
                            playerViewModel.play(media: media, in: recentlyPlayed)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                LocalMediaThumbMini(media: media)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(media.displayTitle)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundColor(BMOTheme.textPrimary)
                                        .lineLimit(2)
                                    Text(media.displayArtist)
                                        .font(.caption)
                                        .foregroundColor(BMOTheme.textSecondary)
                                        .lineLimit(1)
                                    if let played = media.lastPlayedAt {
                                        Text(played, style: .relative) + Text(" ago")
                                            .foregroundColor(BMOTheme.textSecondary)
                                    }
                                }
                                Spacer()
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(BMOTheme.accentYellow)
                                    .font(.subheadline)
                            }
                            .padding(.horizontal)
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                    }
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
                            LazyVStack(alignment: .leading, spacing: 0) {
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
    }

    // MARK: - BMO's Memory Tab
    @ViewBuilder
    private var bmoMemoryTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                
                // 1. Local Library Memory
                VStack(alignment: .leading, spacing: 12) {
                    Text("Saved in Vault Memory")
                        .font(.headline)
                        .foregroundColor(BMOTheme.surfaceTeal)
                        .padding(.horizontal)
                    
                    let memoryFiles = Array(viewModel.libraryViewModel.mediaFiles.filter { $0.isVideo && !$0.isHiddenFromMemory }.suffix(12).reversed())
                    
                    if memoryFiles.isEmpty {
                        Text("No media saved yet. Search and download from BMO-Tube!")
                            .font(.subheadline)
                            .foregroundColor(BMOTheme.textSecondary)
                            .padding(.horizontal)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 16) {
                                ForEach(memoryFiles) { media in
                                    VStack(alignment: .leading, spacing: 8) {
                                        SavedVideoThumbCard(media: media)
                                        
                                        Text(media.title)
                                            .font(.caption.weight(.bold))
                                            .foregroundColor(BMOTheme.textPrimary)
                                            .lineLimit(2)
                                            .frame(width: 140, alignment: .leading)
                                    }
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                }
                .padding(.top, 16)
                
                // 2. Recent Searches
                if !viewModel.recentSearches.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Recent Queries")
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
                }
                
                // 3. Trending
                VStack(alignment: .leading, spacing: 12) {
                    Text("Cached BMO-Tube Data")
                        .font(.headline)
                        .foregroundColor(BMOTheme.surfaceTeal)
                        .padding(.horizontal)

                    if viewModel.trendingResults.isEmpty {
                        HStack {
                            Spacer()
                            ProgressView().tint(BMOTheme.surfaceTeal)
                            Spacer()
                        }
                    } else {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(viewModel.trendingResults.prefix(5)) { video in
                                YouTubeVideoRow(video: video, viewModel: viewModel)
                                    .padding(.horizontal)
                                    .padding(.vertical, 4)
                            }
                        }
                    }
                }
            }
            .padding(.bottom, 24)
        }
        .task {
            if viewModel.trendingResults.isEmpty && !trendingFetchAttempted {
                trendingFetchAttempted = true
                await viewModel.fetchTrending()
            }
        }
    }

    // MARK: - Recommended Tab
    @ViewBuilder
    private var recommendedTab: some View {
        let allMedia = libraryViewModel.mediaFiles.filter { $0.isVideo && !$0.isHiddenFromMemory }
        let recommendations = Array(allMedia.shuffled().prefix(10))
        
        if recommendations.isEmpty {
            Spacer()
            VStack(spacing: 16) {
                Image(systemName: "sparkles.tv")
                    .font(.system(size: 52))
                    .foregroundStyle(BMOTheme.surfaceTeal)
                Text("No Recommendations Yet")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(BMOTheme.textPrimary)
                Text("Save some videos to get recommendations.")
                    .font(.subheadline)
                    .foregroundStyle(BMOTheme.textSecondary)
            }
            Spacer()
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Recommended For You")
                        .font(.title2.weight(.bold))
                        .foregroundColor(.white)
                        .padding(.horizontal)
                        .padding(.top)
                    
                    LazyVStack(spacing: 12) {
                        ForEach(recommendations) { media in
                            Button {
                                playerViewModel.play(media: media, in: recommendations)
                            } label: {
                                MediaCardView(
                                    media: media,
                                    isCurrent: playerViewModel.currentMedia?.id == media.id,
                                    isPlaying: playerViewModel.isPlaying && playerViewModel.currentMedia?.id == media.id
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
                .padding(.bottom, 24)
            }
        }
    }
}

// MARK: - BMO Memory Row (channels/liked — no download button)
struct BMOMemoryRow: View {
    let video: YouTubeSearchResult
    var viewModel: YouTubeViewModel

    var body: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                AsyncImage(url: video.thumbnailUrl) { phase in
                    switch phase {
                    case .empty: Color.white.opacity(0.1)
                    case .success(let image): image.resizable().aspectRatio(contentMode: .fill)
                    case .failure:
                        BMOFaceFallbackView(isVideo: true)
                    @unknown default: EmptyView()
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(Circle())
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(BMOTheme.textPrimary).lineLimit(2)
                Text(video.channelTitle)
                    .font(.caption)
                    .foregroundColor(BMOTheme.textSecondary).lineLimit(1)
            }
            Spacer()
            
            if !video.id.hasPrefix("UC") {
                let state: DownloadState? = {
                    if let _ = viewModel.libraryViewModel.mediaFiles.first(where: { $0.title == video.title }) {
                        return .stored(localURL: URL(fileURLWithPath: ""))
                    }
                    return viewModel.downloadStates[video.id]
                }()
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
    var viewModel: YouTubeViewModel

    var body: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                AsyncImage(url: video.thumbnailUrl) { phase in
                    switch phase {
                    case .empty: Color.white.opacity(0.1)
                    case .success(let image): image.resizable().aspectRatio(contentMode: .fill)
                    case .failure:
                        BMOFaceFallbackView(isVideo: true)
                    @unknown default: EmptyView()
                    }
                }
                .frame(width: 120, height: 68)
                .cornerRadius(BMOTheme.spaceMd)
                .clipped()
                
                if let duration = video.durationDisplay, !duration.isEmpty {
                    Text(duration)
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(Color.black.opacity(0.8))
                        .foregroundColor(.white)
                        .cornerRadius(4)
                        .padding([.bottom, .trailing], 4)
                }
            }

            VStack(alignment: .leading, spacing: BMOTheme.spaceSm) {
                Text(video.title)
                    .font(.subheadline).fontWeight(.medium)
                    .lineLimit(2).foregroundColor(BMOTheme.textPrimary)
                Text(video.channelTitle)
                    .font(.caption).foregroundColor(BMOTheme.textSecondary).lineLimit(1)
            }
            Spacer()
            let state: DownloadState? = {
                if let _ = viewModel.libraryViewModel.mediaFiles.first(where: { $0.title == video.title }) {
                    return .stored(localURL: URL(fileURLWithPath: ""))
                }
                return viewModel.downloadStates[video.id]
            }()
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


// MARK: - Saved Video Thumb Card (BMO Memory Tab)
private struct SavedVideoThumbCard: View {
    let media: MediaFile
    @State private var artworkImage: UIImage? = nil

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.1))
                .frame(width: 140, height: 100)

            if let image = artworkImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 140, height: 100)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                Image(systemName: "play.rectangle.fill")
                    .font(.system(size: 28))
                    .foregroundColor(BMOTheme.surfaceTeal)
            }

            // Duration badge
            if !media.title.isEmpty {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(Color.bmoGreenButton)
                            .padding(4)
                    }
                }
            }
        }
        .frame(width: 140, height: 100)
        .contextMenu {
            MediaItemMenu(media: media)
        }
        .task(id: media.id) {
            artworkImage = await ArtworkCache.shared.imageAsync(for: media, maxPixelSize: 256)
        }
    }
}


// MARK: - Local Media Thumb Mini (History Tab)
private struct LocalMediaThumbMini: View {
    let media: MediaFile
    @State private var artworkImage: UIImage? = nil

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.white.opacity(0.1))
                .frame(width: 60, height: 60)

            if let image = artworkImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 60, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                Image(systemName: media.isVideo ? "play.rectangle.fill" : "music.note")
                    .font(.title3)
                    .foregroundColor(BMOTheme.surfaceTeal)
            }
        }
        .task(id: media.id) {
            if let data = media.artworkData {
                artworkImage = await ArtworkCache.shared.imageAsync(for: media.id.uuidString, data: data, maxPixelSize: 128)
            } else if media.isVideo {
                let url = await MediaLibrary.shared.storedFileURL(for: media)
                artworkImage = await ArtworkCache.shared.imageAsync(for: media.id.uuidString, url: url, maxPixelSize: 128)
            }
        }
    }
}

struct AllMediaView: View {
    @Environment(LibraryViewModel.self) private var libraryViewModel
    @Environment(PlayerViewModel.self) private var playerViewModel
    @State private var filter: MediaFilter = .all
    
    enum MediaFilter: String, CaseIterable {
        case all = "All"
        case video = "Videos"
        case audio = "Audio"
        case youtube = "BMO-Tube"
        case local = "Local"
    }
    
    var filteredMedia: [MediaFile] {
        switch filter {
        case .all:
            return libraryViewModel.mediaFiles
        case .audio:
            return libraryViewModel.mediaFiles.filter { !$0.isVideo }
        case .video:
            return libraryViewModel.mediaFiles.filter { $0.isVideo }
        case .youtube:
            // Assuming BMO-Tube imported files have a specific file extension or title format.
            // BMO-Tube saves as .mp4. We can filter by isVideo and check if it has artist metadata.
            return libraryViewModel.mediaFiles.filter { $0.isVideo && $0.artist != "Unknown Artist" && $0.artist != "BMO Vault" }
        case .local:
            return libraryViewModel.mediaFiles.filter { !$0.isVideo || ($0.artist == "Unknown Artist" || $0.artist == "BMO Vault") }
        }
    }
    
    var body: some View {
        ZStack {
            Color.clear.bmoBackground()
            
            VStack(spacing: 0) {
                // Filter Bar
                Picker("Filter", selection: $filter) {
                    ForEach(MediaFilter.allCases, id: \.self) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
                .padding()
                .background(Color.white.opacity(0.05))
                
                if filteredMedia.isEmpty {
                    Spacer()
                    EmptyStateView(
                        icon: "tray.and.arrow.down.fill",
                        title: "Vault is Empty",
                        message: "Pick files from Files. BMO copies them into your private vault."
                    )
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach(filteredMedia) { media in
                                Button {
                                    playerViewModel.play(media: media, in: filteredMedia)
                                } label: {
                                    MediaCardView(
                                        media: media,
                                        isCurrent: playerViewModel.currentMedia?.id == media.id,
                                        isPlaying: playerViewModel.currentMedia?.id == media.id && playerViewModel.isPlaying
                                    )
                                }
                                .buttonStyle(.plain)
                                .padding(.horizontal, BMOTheme.spaceLg)
                                .contextMenu {
                                    Button {
                                        playerViewModel.play(media: media, in: filteredMedia)
                                    } label: {
                                        Label("Play", systemImage: "play.fill")
                                    }
                                    Divider()
                                    Button(role: .destructive) {
                                        Task {
                                            await libraryViewModel.deleteMediaFile(media)
                                        }
                                    } label: {
                                        Label("Delete from Vault", systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 16)
                    }
                    .padding(.bottom, BMOTheme.bottomNavInset)
                }
            }
        }
        .navigationTitle("All Media")
        .navigationBarTitleDisplayMode(.inline)
    }
}
