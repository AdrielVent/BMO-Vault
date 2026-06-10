import SwiftUI
import UIKit

struct MediaCardView: View {
    let media: MediaFile
    var isCurrent = false
    var isPlaying = false
    @State private var artworkImage: UIImage? = nil

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                if let image = artworkImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 54, height: 54)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else {
                    BMOFaceFallbackView(isVideo: media.isVideo)
                        .frame(width: 54, height: 54)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .frame(width: 54, height: 54)
            .clipped()
            .task(id: media.id) {
                artworkImage = await ArtworkCache.shared.imageAsync(for: media, maxPixelSize: 128)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(media.displayTitle)
                    .font(.headline.weight(.black))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                Text(media.displayArtist)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.bmoCream.opacity(0.72))
                    .lineLimit(1)
            }

            Spacer()

            if media.isFavorite {
                Image(systemName: "heart.fill")
                    .font(.system(size: 16, weight: .black))
                    .foregroundStyle(Color.bmoRed)
            }

            if !media.tagIDs.isEmpty {
                Image(systemName: "tag.fill")
                    .font(.system(size: 15, weight: .black))
                    .foregroundStyle(Color.bmoActionBlue)
            }

            if isCurrent {
                Image(systemName: isPlaying ? "speaker.wave.2.fill" : "speaker.fill")
                    .font(.system(size: 18, weight: .black))
                    .foregroundStyle(Color.bmoGreenButton)
            } else {
                Text(media.durationText)
                    .font(.caption.monospacedDigit().weight(.black))
                    .foregroundStyle(Color.bmoCream.opacity(0.8))
            }
        }
        .roundedHUD()
        .contextMenu {
            MediaItemMenu(media: media)
        }
        .onAppear {
            if media.artworkData != nil {
                if let cached = ArtworkCache.shared.cachedImage(for: media.id.uuidString, maxPixelSize: 128) {
                    self.artworkImage = cached
                }
            }
        }
    }
}

struct BMOFaceFallbackView: View {
    var isVideo: Bool
    
    var body: some View {
        ZStack {
            Rectangle()
                .fill(isVideo ? Color.bmoActionBlue : Color.bmoYellow)
            
            // BMO face design
            VStack(spacing: 4) {
                HStack(spacing: 12) {
                    Circle()
                        .fill(Color.black.opacity(0.8))
                        .frame(width: 6, height: 6)
                    Circle()
                        .fill(Color.black.opacity(0.8))
                        .frame(width: 6, height: 6)
                }
                Rectangle()
                    .fill(Color.black.opacity(0.8))
                    .frame(width: 14, height: 3)
                    .cornerRadius(1.5)
            }
            .offset(y: 2)
        }
    }
}

#if DEBUG_PREVIEWS
#Preview {
    MediaCardView(
        media: MediaFile(
            originalFilename: "demo.mp3",
            storedFilename: "demo.mp3",
            fileExtension: "mp3",
            contentTypeIdentifier: "public.mp3",
            kind: .audio,
            title: "Demo Track",
            artist: "BMO Vault",
            duration: 184
        )
    )
    .padding()
    .background(Color.bmoDeepBackground)
}

#endif
