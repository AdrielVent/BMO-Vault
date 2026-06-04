import AVFoundation
import Foundation
import ImageIO
import UIKit

struct MediaMetadata: Sendable {
    var title: String?
    var artist: String?
    var albumTitle: String?
    var duration: TimeInterval
    var artworkData: Data?

    static let empty = MediaMetadata(
        title: nil,
        artist: nil,
        albumTitle: nil,
        duration: 0,
        artworkData: nil
    )
}

enum MetadataServiceError: Error {
    case unreadableAsset
}

final class MetadataService: Sendable {
    func loadMetadata(from url: URL) async throws -> MediaMetadata {
        let asset = AVURLAsset(url: url)

        let duration = try await loadDuration(from: asset)
        let metadata = (try? await asset.load(.commonMetadata)) ?? []

        let title = await metadata.bmoStringValue(for: .commonIdentifierTitle)
        let artist = await metadata.bmoStringValue(for: .commonIdentifierArtist)
        let albumTitle = await metadata.bmoStringValue(for: .commonIdentifierAlbumName)
        let embeddedArtworkData = await metadata.bmoDataValue(for: .commonIdentifierArtwork)
        let artworkData: Data?
        if let embeddedArtworkData {
            artworkData = await normalizedArtworkData(from: embeddedArtworkData)
        } else {
            artworkData = await localVideoThumbnailData(from: asset)
        }

        return MediaMetadata(
            title: title,
            artist: artist,
            albumTitle: albumTitle,
            duration: duration,
            artworkData: artworkData
        )
    }

    private func loadDuration(from asset: AVURLAsset) async throws -> TimeInterval {
        let duration = try await asset.load(.duration)

        guard duration.isNumeric, duration.seconds.isFinite, duration.seconds > 0 else {
            return 0
        }

        return duration.seconds
    }

    private func localVideoThumbnailData(from asset: AVURLAsset) async -> Data? {
        guard ((try? await asset.loadTracks(withMediaType: .video))?.isEmpty == false) else {
            return nil
        }

        return await Task.detached(priority: .utility) {
            let imageGenerator = AVAssetImageGenerator(asset: asset)
            imageGenerator.appliesPreferredTrackTransform = true
            imageGenerator.maximumSize = CGSize(width: 512, height: 512)

            guard let cgImage = try? imageGenerator.copyCGImage(
                at: CMTime(seconds: 0.5, preferredTimescale: 600),
                actualTime: nil
            ) else {
                return nil
            }

            return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.72)
        }.value
    }

    private func normalizedArtworkData(from data: Data) async -> Data? {
        await Task.detached(priority: .utility) {
            let maxPixelSize = 512
            let options: [CFString: Any] = [
                kCGImageSourceShouldCache: false,
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
            ]

            guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
                  let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
                return nil
            }

            return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.72)
        }.value
    }
}

private extension Array where Element == AVMetadataItem {
    func bmoStringValue(for identifier: AVMetadataIdentifier) async -> String? {
        let items = AVMetadataItem.metadataItems(from: self, filteredByIdentifier: identifier)

        for item in items {
            let value = try? await item.load(.stringValue)
            let trimmedValue = value?.trimmingCharacters(in: .whitespacesAndNewlines)

            if let trimmedValue, !trimmedValue.isEmpty {
                return trimmedValue
            }
        }

        return nil
    }

    func bmoDataValue(for identifier: AVMetadataIdentifier) async -> Data? {
        let items = AVMetadataItem.metadataItems(from: self, filteredByIdentifier: identifier)

        for item in items {
            if let data = try? await item.load(.dataValue) {
                return data
            }
        }

        return nil
    }
}
