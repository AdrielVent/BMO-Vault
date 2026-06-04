import SwiftUI

struct MusicView: View {
    @EnvironmentObject private var authService: YouTubeAuthService
    @EnvironmentObject private var youtubeViewModel: YouTubeViewModel
    @EnvironmentObject private var libraryViewModel: LibraryViewModel
    @EnvironmentObject private var playerViewModel: PlayerViewModel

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
