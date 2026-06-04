import Foundation
import MediaPlayer
import UIKit

struct NowPlayingRemoteCommandHandlers: Sendable {
    var play: @MainActor @Sendable () -> Void
    var pause: @MainActor @Sendable () -> Void
    var togglePlayPause: @MainActor @Sendable () -> Void
    var nextTrack: @MainActor @Sendable () -> Void
    var previousTrack: @MainActor @Sendable () -> Void
    var skipForward: @MainActor @Sendable () -> Void
    var skipBackward: @MainActor @Sendable () -> Void
    var changePlaybackPosition: @MainActor @Sendable (TimeInterval) -> Void
}

@MainActor
final class NowPlayingService {
    static let shared = NowPlayingService()

    private init() {}

    func configureRemoteCommands(handlers: NowPlayingRemoteCommandHandlers) {
        let commandCenter = MPRemoteCommandCenter.shared()

        commandCenter.playCommand.removeTarget(nil)
        commandCenter.pauseCommand.removeTarget(nil)
        commandCenter.togglePlayPauseCommand.removeTarget(nil)
        commandCenter.nextTrackCommand.removeTarget(nil)
        commandCenter.previousTrackCommand.removeTarget(nil)
        commandCenter.skipForwardCommand.removeTarget(nil)
        commandCenter.skipBackwardCommand.removeTarget(nil)
        commandCenter.changePlaybackPositionCommand.removeTarget(nil)

        commandCenter.playCommand.isEnabled = true
        commandCenter.pauseCommand.isEnabled = true
        commandCenter.togglePlayPauseCommand.isEnabled = true
        commandCenter.nextTrackCommand.isEnabled = true
        commandCenter.previousTrackCommand.isEnabled = true
        commandCenter.skipForwardCommand.isEnabled = true
        commandCenter.skipBackwardCommand.isEnabled = true
        commandCenter.changePlaybackPositionCommand.isEnabled = true

        commandCenter.skipForwardCommand.preferredIntervals = [15]
        commandCenter.skipBackwardCommand.preferredIntervals = [15]

        commandCenter.playCommand.addTarget { @Sendable _ in
            Task { @MainActor in handlers.play() }
            return .success
        }

        commandCenter.pauseCommand.addTarget { @Sendable _ in
            Task { @MainActor in handlers.pause() }
            return .success
        }

        commandCenter.togglePlayPauseCommand.addTarget { @Sendable _ in
            Task { @MainActor in handlers.togglePlayPause() }
            return .success
        }

        commandCenter.nextTrackCommand.addTarget { @Sendable _ in
            Task { @MainActor in handlers.nextTrack() }
            return .success
        }

        commandCenter.previousTrackCommand.addTarget { @Sendable _ in
            Task { @MainActor in handlers.previousTrack() }
            return .success
        }

        commandCenter.skipForwardCommand.addTarget { @Sendable _ in
            Task { @MainActor in handlers.skipForward() }
            return .success
        }

        commandCenter.skipBackwardCommand.addTarget { @Sendable _ in
            Task { @MainActor in handlers.skipBackward() }
            return .success
        }

        commandCenter.changePlaybackPositionCommand.addTarget { @Sendable event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }

            let positionTime = event.positionTime

            Task { @MainActor in
                handlers.changePlaybackPosition(positionTime)
            }

            return .success
        }
    }

    func update(
        media: MediaFile?,
        elapsedTime: TimeInterval,
        duration: TimeInterval,
        isPlaying: Bool,
        isAudioOnly: Bool,
        playbackRate: Float,
        canSkipToNext: Bool,
        canSkipToPrevious: Bool
    ) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.update(
                    media: media,
                    elapsedTime: elapsedTime,
                    duration: duration,
                    isPlaying: isPlaying,
                    isAudioOnly: isAudioOnly,
                    playbackRate: playbackRate,
                    canSkipToNext: canSkipToNext,
                    canSkipToPrevious: canSkipToPrevious
                )
            }
            return
        }

        guard let media else {
            clear()
            return
        }

        let resolvedDuration = max(duration, media.duration, 0)
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: media.displayTitle,
            MPMediaItemPropertyArtist: media.displayArtist,
            MPMediaItemPropertyPlaybackDuration: resolvedDuration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: min(max(elapsedTime, 0), max(resolvedDuration, 0)),
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(playbackRate) : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: Double(playbackRate),
            MPNowPlayingInfoPropertyMediaType: media.isVideo && !isAudioOnly
                ? MPNowPlayingInfoMediaType.video.rawValue
                : MPNowPlayingInfoMediaType.audio.rawValue
        ]

        if let albumTitle = media.albumTitle, !albumTitle.isEmpty {
            info[MPMediaItemPropertyAlbumTitle] = albumTitle
        }

        if let image = artworkImage(for: media) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { @Sendable _ in
                image
            }
        }

        applyNowPlayingInfo(
            info,
            canSkipToNext: canSkipToNext,
            canSkipToPrevious: canSkipToPrevious,
            canChangePlaybackPosition: resolvedDuration > 0
        )
    }

    func clear() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.clear()
            }
            return
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private func applyNowPlayingInfo(
        _ info: [String: Any],
        canSkipToNext: Bool,
        canSkipToPrevious: Bool,
        canChangePlaybackPosition: Bool
    ) {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        let commandCenter = MPRemoteCommandCenter.shared()
        commandCenter.nextTrackCommand.isEnabled = canSkipToNext
        commandCenter.previousTrackCommand.isEnabled = canSkipToPrevious
        commandCenter.changePlaybackPositionCommand.isEnabled = canChangePlaybackPosition
    }

    private func artworkImage(for media: MediaFile) -> UIImage? {
        if let artworkData = media.artworkData,
           artworkData.count <= 2_000_000,
           let image = UIImage(data: artworkData) {
            return image
        }

        return fallbackArtwork(for: media)
    }

    private func fallbackArtwork(for media: MediaFile) -> UIImage {
        let size = CGSize(width: 512, height: 512)
        let renderer = UIGraphicsImageRenderer(size: size)

        return renderer.image { context in
            UIColor(red: 0.71, green: 0.93, blue: 0.78, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))

            let screenRect = CGRect(x: 54, y: 74, width: 404, height: 250)
            let screenPath = UIBezierPath(roundedRect: screenRect, cornerRadius: 36)
            UIColor(red: 0.02, green: 0.17, blue: 0.14, alpha: 1).setStroke()
            screenPath.lineWidth = 16
            screenPath.stroke()

            UIColor(red: 0.18, green: 0.53, blue: 0.93, alpha: 1).setFill()
            let iconRect = CGRect(x: 188, y: 152, width: 136, height: 94)
            UIBezierPath(roundedRect: iconRect, cornerRadius: 18).fill()

            let title = media.isVideo ? "VIDEO" : "AUDIO"
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 44, weight: .black),
                .foregroundColor: UIColor(red: 0.02, green: 0.17, blue: 0.14, alpha: 1)
            ]
            let titleSize = title.size(withAttributes: attributes)
            title.draw(
                at: CGPoint(x: (size.width - titleSize.width) / 2, y: 365),
                withAttributes: attributes
            )
        }
    }
}
