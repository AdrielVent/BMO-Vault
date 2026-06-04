import SwiftUI
import UIKit

struct MediaCardView: View {
    let media: MediaFile
    var isCurrent = false
    var isPlaying = false

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                if let image = safeArtworkImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 54, height: 54)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(media.isVideo ? Color.bmoActionBlue : Color.bmoYellow)

                    Image(systemName: media.isVideo ? "film.fill" : "music.note")
                        .font(.system(size: 22, weight: .black))
                        .foregroundStyle(.black)
                }
            }
            .frame(width: 54, height: 54)
            .clipped()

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
    }

    private var safeArtworkImage: UIImage? {
        guard let artworkData = media.artworkData,
              artworkData.count <= 2_000_000 else {
            return nil
        }

        return UIImage(data: artworkData)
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
