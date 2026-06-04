import SwiftUI
import AVFoundation

struct MiniPlayerBar: View {
    var title: String
    var subtitle: String
    var isPlaying: Bool
    var onPlayPause: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "waveform")
                .font(.system(size: 22, weight: .black))
                .foregroundStyle(Color.bmoYellow)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Color.bmoCream.opacity(0.68))
                    .lineLimit(1)
            }

            Spacer()

            Button(action: onPlayPause) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 16, weight: .black))
                    .frame(width: 38, height: 38)
                    .background(Color.bmoRed, in: Circle())
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.72), lineWidth: 3))
                    .foregroundStyle(.black)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPlaying ? "Pause" : "Play")
        }
        .roundedHUD()
    }
}



struct GlobalMiniPlayer: View {
    @Binding var showFullPlayer: Bool
    @EnvironmentObject private var playerViewModel: PlayerViewModel
    @State private var artworkImage: UIImage? = nil
    
    var body: some View {
        if let media = playerViewModel.currentMedia {
            VStack(spacing: 0) {
                // Progress Bar
                GeometryReader { geo in
                    Rectangle()
                        .fill(Color.bmoActionBlue)
                        .frame(width: geo.size.width * CGFloat(playerViewModel.duration > 0 ? playerViewModel.currentTime / playerViewModel.duration : 0))
                }
                .frame(height: 3)
                .background(Color.white.opacity(0.1))
                
                HStack(spacing: 12) {
                    // Artwork / Vinyl
                    if let uiImage = artworkImage {
                        Image(uiImage: uiImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 44, height: 44)
                            .clipShape(Circle())
                            .rotationEffect(.degrees(playerViewModel.isPlaying ? 360 : 0))
                            .animation(.linear(duration: 4.0).repeatForever(autoreverses: false), value: playerViewModel.isPlaying)
                    } else {
                        Circle()
                            .fill(Color.bmoActionBlue)
                            .frame(width: 44, height: 44)
                            .overlay(
                                Image(systemName: "music.note")
                                    .foregroundColor(.white)
                            )
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(playerViewModel.title)
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        
                        Text(playerViewModel.subtitle)
                            .font(.caption)
                            .foregroundColor(BMOTheme.textSecondary)
                            .lineLimit(1)
                    }
                    
                    Spacer(minLength: 0)
                    
                    // Controls
                    Button {
                        BMOSoundManager.shared.playClick()
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        playerViewModel.togglePlayPause()
                    } label: {
                        Image(systemName: playerViewModel.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                            .frame(width: 44, height: 44)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial)
                .onTapGesture {
                    showFullPlayer = true
                }
                .task(id: media.id) {
                    if let data = media.artworkData, let img = UIImage(data: data) {
                        await MainActor.run { artworkImage = img }
                    } else {
                        await MainActor.run { artworkImage = nil }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal)
            .padding(.bottom, 8)
            .shadow(color: .black.opacity(0.5), radius: 10, y: 5)
            .matchedGeometryEffect(id: "player", in: Namespace().wrappedValue)
        }
    }
}
