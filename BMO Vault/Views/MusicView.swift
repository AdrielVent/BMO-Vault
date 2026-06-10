import SwiftUI

struct YouTubeLikedVideosView: View {
    @Environment(YouTubeAuthService.self) private var authService
    @Environment(YouTubeViewModel.self) private var youtubeViewModel
    @Environment(LibraryViewModel.self) private var libraryViewModel
    @Environment(PlayerViewModel.self) private var playerViewModel

    @State private var musicTracks: [YouTubeSearchResult] = []
    @State private var isLoading = false
    @State private var errorMessage: String? = nil

    let columns = [
        GridItem(.adaptive(minimum: 150), spacing: 16)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                Color.bmoDeepBackground.ignoresSafeArea()
                
                if !authService.isAuthenticated {
                    VStack(spacing: 20) {
                        Image(systemName: "music.note")
                            .font(.system(size: 64, weight: .bold))
                            .foregroundStyle(Color.bmoYellow)
                        Text("Connect YouTube")
                            .font(.title2.weight(.black))
                            .foregroundStyle(Color.bmoScreenInk)
                        Text("Login to sync your Liked Music.")
                            .font(.subheadline)
                            .foregroundStyle(Color.bmoScreenInk.opacity(0.7))
                        
                        ChunkyButton(tint: .bmoActionBlue) {
                            Task {
                                try? await authService.login()
                                await loadMusic()
                            }
                        } label: {
                            Text("Login with Google")
                        }
                    }
                } else if isLoading {
                    ProgressView()
                        .tint(Color.bmoYellow)
                        .scaleEffect(1.5)
                } else if let errorMessage {
                    VStack {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 40))
                            .foregroundStyle(Color.red)
                        Text(errorMessage)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Color.bmoScreenInk)
                            .padding()
                        ChunkyButton(tint: .bmoActionBlue) {
                            Task { await loadMusic() }
                        } label: {
                            Text("Retry")
                        }
                    }
                } else if musicTracks.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "music.mic")
                            .font(.system(size: 50))
                            .foregroundStyle(Color.bmoYellow)
                        Text("No Music Found")
                            .font(.headline)
                            .foregroundStyle(Color.bmoScreenInk)
                        Text("Like more music videos on YouTube!")
                            .font(.caption)
                    }
                } else {
                    List {
                        ForEach(musicTracks) { track in
                            MusicTrackCell(track: track)
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    playMusic(track: track)
                                }
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        Task {
                                            // Find the corresponding MediaFile in the library
                                            if let media = libraryViewModel.mediaFiles.first(where: { $0.title == track.title || $0.originalFilename.contains(track.id) }) {
                                                await libraryViewModel.deleteMediaFile(media)
                                            }
                                        }
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Music")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.bmoDeepBackground, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                if authService.isAuthenticated {
                    if !musicTracks.isEmpty {
                        ToolbarItem(placement: .topBarLeading) {
                            Button {
                                for track in musicTracks {
                                    youtubeViewModel.download(video: track)
                                }
                            } label: {
                                Image(systemName: "square.and.arrow.down.on.square.fill")
                                    .foregroundStyle(Color.bmoActionBlue)
                            }
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            Task { await loadMusic() }
                        } label: {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .foregroundStyle(Color.bmoActionBlue)
                        }
                    }
                }
            }
            .task {
                if authService.isAuthenticated {
                    await loadMusic()
                }
            }
        }
    }

    private func loadMusic() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        do {
            musicTracks = try await authService.fetchLikedVideos()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    @MainActor
    private func playMusic(track: YouTubeSearchResult) {
        BMOSoundManager.shared.playClick()
        
        let youtubeVM = self.youtubeViewModel
        let playerVM = self.playerViewModel
        
        // Initiate the download in the background
        youtubeVM.download(video: track)
        
        // Set audio-only mode to trigger the spinning vinyl HUD in PlayerView
        // The actual playback will begin once the track finishes downloading
        // or we implement streaming.
        playerVM.setAudioOnly(true)
    }
}

struct MusicTrackCell: View {
    let track: YouTubeSearchResult
    
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.bmoPanel)
                    .frame(width: 60, height: 60)
                
                AsyncImage(url: track.thumbnailUrl) { phase in
                    switch phase {
                    case .empty:
                        ProgressView().tint(.white)
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    case .failure:
                        Image(systemName: "music.note")
                            .font(.title2)
                            .foregroundStyle(Color.bmoScreenInk.opacity(0.3))
                    @unknown default:
                        EmptyView()
                    }
                }
                .frame(width: 60, height: 60)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                
                // Add a play overlay indicator
                Circle()
                    .fill(Color.black.opacity(0.4))
                    .frame(width: 24, height: 24)
                    .overlay(
                        Image(systemName: "play.fill")
                            .font(.caption2)
                            .foregroundStyle(.white)
                            .offset(x: 1)
                    )
            }
            .clipped()
            
            VStack(alignment: .leading, spacing: 4) {
                // Clean the track title directly for display
                Text(cleanTitle(track.title))
                    .font(.headline.weight(.black))
                    .foregroundStyle(Color.bmoScreenInk)
                    .lineLimit(1)
                
                Text(track.channelTitle)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.bmoScreenInk.opacity(0.7))
                    .lineLimit(1)
            }
            
            Spacer()
        }
    }
    
    private func cleanTitle(_ rawTitle: String) -> String {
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
        var cleaned = rawTitle
        for pattern in patterns {
            cleaned = cleaned.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
        }
        return cleaned.trimmingCharacters(in: CharacterSet(charactersIn: " -|")).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct PlaylistsView: View {
    @Environment(LibraryViewModel.self) private var libraryViewModel
    @Environment(PlayerViewModel.self) private var playerViewModel
    
    @State private var showingNewPlaylistSheet = false
    @State private var newPlaylistName = ""

    let columns = [GridItem(.adaptive(minimum: 150), spacing: 16)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: BMOTheme.spaceLg) {
                    
                    // Smart Shelves
                    Text("Smart Shelves")
                        .font(.title2.weight(.black))
                        .foregroundStyle(BMOTheme.textPrimary)
                        .padding(.horizontal, BMOTheme.spaceLg)
                    
                    VStack(spacing: BMOTheme.spaceMd) {
                        NavigationLink(destination: YouTubeLikedVideosView()) {
                            SmartShelfCard(title: "Liked Videos", icon: "heart.fill", color: .bmoRed)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, BMOTheme.spaceLg)
                    }
                    
                    // Road Trip Ready Banner
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Road Trip Ready")
                                    .font(.title3.weight(.bold))
                                    .foregroundColor(BMOTheme.surfaceTeal)
                                Text(offlineSummary)
                                    .font(.caption)
                                    .foregroundColor(BMOTheme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "car.fill")
                                .font(.title)
                                .foregroundColor(BMOTheme.surfaceTeal)
                        }
                        
                        Button {
                            let queue = libraryViewModel.mediaFiles
                            if let first = queue.first {
                                BMOSoundManager.shared.playClick()
                                playerViewModel.play(media: first, in: queue)
                            }
                        } label: {
                            HStack {
                                Image(systemName: "play.fill")
                                Text("Play Road Trip Pack")
                                    .font(.headline)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(BMOTheme.accentYellow)
                            .foregroundColor(BMOTheme.bgDark)
                            .cornerRadius(8)
                        }
                    }
                    .padding(16)
                    .background(Color.bmoScreenInk.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(BMOTheme.surfaceTeal.opacity(0.3), lineWidth: 1)
                    )
                    .cornerRadius(16)
                    .padding(.horizontal, BMOTheme.spaceLg)

                    // User Cartridges
                    HStack {
                        Text("My Cartridges")
                            .font(.title2.weight(.black))
                            .foregroundStyle(BMOTheme.textPrimary)
                        
                        Spacer()
                        
                        Button {
                            showingNewPlaylistSheet = true
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundStyle(BMOTheme.accentYellow)
                        }
                    }
                    .padding(.horizontal, BMOTheme.spaceLg)

                    if libraryViewModel.playlists.isEmpty {
                        VStack(spacing: BMOTheme.spaceMd) {
                            Image(systemName: "gamecontroller.fill")
                                .font(.system(size: 40))
                                .foregroundStyle(BMOTheme.textSecondary)
                            Text("No Cartridges Yet")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(BMOTheme.textPrimary)
                            Text("Tap the + to create a new media cartridge.")
                                .font(.caption)
                                .foregroundStyle(BMOTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                    } else {
                        LazyVGrid(columns: columns, spacing: 16) {
                            ForEach(libraryViewModel.playlists) { playlist in
                                NavigationLink(destination: PlaylistDetailView(playlist: playlist)) {
                                    PlaylistCardView(playlist: playlist)
                                }
                            }
                        }
                        .padding(.horizontal, BMOTheme.spaceLg)
                    }
                }
                .padding(.vertical, BMOTheme.spaceLg)
                .padding(.bottom, 96) // Mini player space
            }
            .bmoBackground()
            .navigationTitle("Cartridges")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingNewPlaylistSheet) {
                newPlaylistSheet
            }
        }
    }
    
    /// Real totals from the on-device library — duration and item count.
    private var offlineSummary: String {
        let files = libraryViewModel.mediaFiles
        guard !files.isEmpty else { return "Import media to build your pack" }
        let totalSeconds = files.compactMap(\.duration).reduce(0, +)
        let hours = Int(totalSeconds) / 3600
        let minutes = (Int(totalSeconds) % 3600) / 60
        let durationText = hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
        return "\(durationText) offline  •  \(files.count) item\(files.count == 1 ? "" : "s")"
    }

    private var newPlaylistSheet: some View {
        NavigationStack {
            VStack(spacing: 20) {
                TextField("Cartridge Name", text: $newPlaylistName)
                    .textFieldStyle(.roundedBorder)
                    .padding()
                
                ChunkyButton(tint: BMOTheme.accentYellow) {
                    if !newPlaylistName.isEmpty {
                        Task {
                            let _ = await libraryViewModel.createPlaylist(named: newPlaylistName)
                            newPlaylistName = ""
                            showingNewPlaylistSheet = false
                        }
                    }
                } label: {
                    Text("Create")
                        .foregroundColor(BMOTheme.bgDark)
                }
                Spacer()
            }
            .bmoBackground()
            .navigationTitle("New Cartridge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showingNewPlaylistSheet = false }
                        .foregroundStyle(BMOTheme.textSecondary)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct SmartShelfCard: View {
    let title: String
    let icon: String
    let color: Color
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
            Text(title)
                .font(.headline.weight(.black))
                .foregroundStyle(BMOTheme.textPrimary)
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(BMOTheme.textSecondary)
        }
        .padding()
        .vaultGlassSurface(cornerRadius: 16)
    }
}

struct PlaylistCardView: View {
    let playlist: Playlist
    
    var body: some View {
        VStack(alignment: .leading) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.bmoMutedTeal)
                    .aspectRatio(1, contentMode: .fill)
                
                Image(systemName: "music.note.list")
                    .font(.system(size: 32, weight: .black))
                    .foregroundStyle(Color.black.opacity(0.5))
            }
            
            Text(playlist.name)
                .font(.headline.weight(.black))
                .foregroundStyle(BMOTheme.textPrimary)
                .lineLimit(1)
            
            Text("\(playlist.mediaIDs.count) tracks")
                .font(.subheadline)
                .foregroundStyle(BMOTheme.textSecondary)
        }
    }
}

struct PlaylistDetailView: View {
    let playlist: Playlist
    @Environment(LibraryViewModel.self) private var libraryViewModel
    @Environment(PlayerViewModel.self) private var playerViewModel
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        List {
            let mediaFiles = libraryViewModel.mediaFiles.filter { playlist.mediaIDs.contains($0.id) }
            
            if mediaFiles.isEmpty {
                Text("Playlist is empty.")
                    .foregroundStyle(BMOTheme.textSecondary)
                    .listRowBackground(Color.clear)
            } else {
                ForEach(mediaFiles) { media in
                    Button {
                        playerViewModel.play(media: media, in: mediaFiles)
                    } label: {
                        MediaCardView(
                            media: media,
                            isCurrent: playerViewModel.currentMedia?.id == media.id,
                            isPlaying: playerViewModel.currentMedia?.id == media.id && playerViewModel.isPlaying
                        )
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
                .onDelete { indexSet in
                    // In a real app we'd update the playlist to remove the media ID
                }
            }
        }
        .listStyle(.plain)
        .bmoBackground()
        .navigationTitle(playlist.name)
        .toolbar {
            ToolbarItem(placement: .destructiveAction) {
                Button(role: .destructive) {
                    Task {
                        await libraryViewModel.deletePlaylist(playlist)
                        dismiss()
                    }
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(.red)
                }
            }
        }
    }
}
