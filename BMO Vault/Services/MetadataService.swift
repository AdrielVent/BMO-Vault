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

final class ArtworkCache: @unchecked Sendable {
    static let shared = ArtworkCache()
    
    private let cache = NSCache<NSString, UIImage>()
    
    private init() {
        cache.countLimit = 150
        cache.totalCostLimit = 1024 * 1024 * 50 // 50 MB
    }
    
    /// Synchronous fetch if already cached. Returns nil immediately if not cached.
    func cachedImage(for id: String, maxPixelSize: Int = 192) -> UIImage? {
        let key = "\(id)-\(maxPixelSize)" as NSString
        return cache.object(forKey: key)
    }
    
    /// Asynchronous fetch with downsampling.
    func imageAsync(for id: String, data: Data, maxPixelSize: Int = 192) async -> UIImage? {
        let key = "\(id)-\(maxPixelSize)" as NSString
        
        if let cached = cache.object(forKey: key) {
            return cached
        }
        
        return await Task.detached(priority: .userInitiated) {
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
            
            let image = UIImage(cgImage: cgImage)
            // NSCache is thread-safe, so we can set it from the detached task
            self.cache.setObject(image, forKey: key, cost: data.count)
            return image
        }.value
    }
    
    /// Asynchronous fetch generating from AVURLAsset for videos missing artwork data
    func imageAsync(for id: String, url: URL, maxPixelSize: Int = 192) async -> UIImage? {
        let key = "\(id)-\(maxPixelSize)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        
        let asset = AVURLAsset(url: url)
        return await Task.detached(priority: .userInitiated) {
            let imageGenerator = AVAssetImageGenerator(asset: asset)
            imageGenerator.appliesPreferredTrackTransform = true
            imageGenerator.maximumSize = CGSize(width: CGFloat(maxPixelSize), height: CGFloat(maxPixelSize))
            
            guard let cgImage = try? imageGenerator.copyCGImage(at: CMTime(seconds: 0.5, preferredTimescale: 600), actualTime: nil) else {
                return nil
            }
            let image = UIImage(cgImage: cgImage)
            self.cache.setObject(image, forKey: key)
            return image
        }.value
    }
    /// Unified asynchronous fetch for a MediaFile (handles artworkData or local video thumbnail fallback)
    func imageAsync(for media: MediaFile, maxPixelSize: Int = 192) async -> UIImage? {
        if let data = media.artworkData {
            return await imageAsync(for: media.id.uuidString, data: data, maxPixelSize: maxPixelSize)
        } else if media.isVideo {
            let url = await MediaLibrary.shared.storedFileURL(for: media)
            return await imageAsync(for: media.id.uuidString, url: url, maxPixelSize: maxPixelSize)
        }
        return nil
    }
    
    func clearThumbnailCache(for id: String) {
        // Clear common sizes
        cache.removeObject(forKey: "\(id)-192" as NSString)
        cache.removeObject(forKey: "\(id)-128" as NSString)
        cache.removeObject(forKey: "\(id)-256" as NSString)
    }
}
