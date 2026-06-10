import Observation
import AVFoundation
import ActivityKit
import Foundation

@Observable
@MainActor
final class PlayerViewModel {
    var isDirectImporting = false
    var directImportMessage: String?

    private let playbackService: PlaybackService
    private let mediaLibrary: MediaLibrary

    init(
        playbackService: PlaybackService = .shared,
        mediaLibrary: MediaLibrary = .shared
    ) {
        self.playbackService = playbackService
        self.mediaLibrary = mediaLibrary
    }

    var currentMedia: MediaFile? { playbackService.currentMedia }
    var isPlaying: Bool { playbackService.isPlaying }
    var isAudioOnly: Bool { playbackService.isAudioOnly }
    var currentTime: TimeInterval { playbackService.currentTime }
    var duration: TimeInterval { playbackService.duration }
    var playbackRate: Float { playbackService.playbackRate }
    var repeatMode: PlaybackRepeatMode { playbackService.repeatMode }
    var isShuffleEnabled: Bool { playbackService.isShuffleEnabled }
    var isStudyModeEnabled: Bool { playbackService.isStudyModeEnabled }
    var studyMarkers: [MediaFile.StudyMarker] { playbackService.studyMarkers }
    var errorMessage: String? { playbackService.errorMessage }

    var canSkipToNext: Bool { playbackService.canSkipToNext }
    var canSkipToPrevious: Bool { playbackService.canSkipToPrevious }

    var player: AVPlayer {
        playbackService.player
    }

    var title: String {
        currentMedia?.displayTitle ?? "No Track Selected"
    }

    var subtitle: String {
        currentMedia?.displayArtist ?? "Vault is ready"
    }

    var isVideoVisible: Bool {
        currentMedia?.isVideo == true && !isAudioOnly
    }

    var supportedPlaybackRates: [Float] {
        playbackService.supportedPlaybackRates
    }



    func play(media: MediaFile, in queue: [MediaFile]) {
        playbackService.play(media: media, in: queue)
    }

    func stopPlaybackIfCurrentMediaDeleted(_ mediaID: UUID) {
        playbackService.stopPlaybackIfCurrentMediaDeleted(mediaID)
    }

    func importAndPlay(urls: [URL]) async -> MediaImportReport {
        guard !urls.isEmpty else {
            let emptyReport = MediaImportReport()
            directImportMessage = emptyReport.summary
            return emptyReport
        }

        isDirectImporting = true
        directImportMessage = "BMO is copying your file into the vault."

        let accessedURLs = urls.filter { $0.startAccessingSecurityScopedResource() }
        let report = await mediaLibrary.importMedia(from: urls)
        for url in accessedURLs {
            url.stopAccessingSecurityScopedResource()
        }

        let playableMedia = report.imported.first ?? report.duplicates.first

        if let playableMedia {
            let snapshot = try? await mediaLibrary.loadSnapshot()
            let queue = snapshot?.mediaFiles ?? [playableMedia]
            directImportMessage = "Ready: \(playableMedia.displayTitle)"
            playbackService.play(media: playableMedia, in: queue)
        } else if let failure = report.failures.first {
            directImportMessage = failure.reason
        } else {
            directImportMessage = report.summary
        }

        isDirectImporting = false
        return report
    }

    func togglePlayPause() {
        playbackService.togglePlayPause()
    }

    func skipForward() {
        playbackService.skipForward()
    }

    func skipBackward() {
        playbackService.skipBackward()
    }

    func skipToNext() {
        playbackService.skipToNext()
    }

    func skipToPrevious() {
        playbackService.skipToPrevious()
    }

    func seek(to seconds: TimeInterval) {
        playbackService.seek(to: seconds)
    }

    func seek(to marker: MediaFile.StudyMarker) {
        playbackService.seek(to: marker)
    }

    func setStudyModeEnabled(_ isEnabled: Bool) {
        playbackService.setStudyModeEnabled(isEnabled)
    }

    func addStudyMarker(text: String? = nil) {
        Task {
            await playbackService.addStudyMarker(text: text)
        }
    }

    func removeStudyMarker(_ markerID: MediaFile.StudyMarker.ID) {
        Task {
            await playbackService.removeStudyMarker(markerID)
        }
    }

    func setPlaybackRate(_ rate: Float) {
        playbackService.setPlaybackRate(rate)
    }

    func setAudioOnly(_ isEnabled: Bool) {
        playbackService.setAudioOnly(isEnabled)
    }

    func toggleRepeatMode() {
        playbackService.toggleRepeatMode()
    }

    func toggleShuffle() {
        playbackService.toggleShuffle()
    }
}
