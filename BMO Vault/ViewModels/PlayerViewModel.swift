import Combine
import AVFoundation
import ActivityKit
import Foundation

@MainActor
final class PlayerViewModel: ObservableObject {
    @Published private(set) var currentMedia: MediaFile?
    @Published private(set) var isPlaying = false
    @Published private(set) var isAudioOnly = true
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published private(set) var playbackRate: Float = 1.0
    @Published private(set) var repeatMode: PlaybackRepeatMode = .off
    @Published private(set) var isShuffleEnabled = false
    @Published private(set) var canSkipToNext = false
    @Published private(set) var canSkipToPrevious = false
    @Published private(set) var errorMessage: String?

    @Published private(set) var isDirectImporting = false
    @Published private(set) var directImportMessage: String?

    private let playbackService: PlaybackService

    private let mediaLibrary: MediaLibrary
    private var cancellables: Set<AnyCancellable> = []

    init(
        playbackService: PlaybackService = .shared,
        mediaLibrary: MediaLibrary = .shared
    ) {
        self.playbackService = playbackService
        self.mediaLibrary = mediaLibrary
        bindPlaybackService()
    }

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



    private func bindPlaybackService() {
        playbackService.$currentMedia
            .receive(on: DispatchQueue.main)
            .sink { [weak self] val in self?.currentMedia = val }
            .store(in: &cancellables)

        playbackService.$isPlaying
            .receive(on: DispatchQueue.main)
            .sink { [weak self] val in self?.isPlaying = val }
            .store(in: &cancellables)

        playbackService.$isAudioOnly
            .receive(on: DispatchQueue.main)
            .sink { [weak self] val in self?.isAudioOnly = val }
            .store(in: &cancellables)

        playbackService.$currentTime
            .receive(on: DispatchQueue.main)
            .sink { [weak self] val in self?.currentTime = val }
            .store(in: &cancellables)

        playbackService.$duration
            .receive(on: DispatchQueue.main)
            .sink { [weak self] val in self?.duration = val }
            .store(in: &cancellables)

        playbackService.$playbackRate
            .receive(on: DispatchQueue.main)
            .sink { [weak self] val in self?.playbackRate = val }
            .store(in: &cancellables)

        playbackService.$repeatMode
            .receive(on: DispatchQueue.main)
            .sink { [weak self] val in self?.repeatMode = val }
            .store(in: &cancellables)

        playbackService.$isShuffleEnabled
            .receive(on: DispatchQueue.main)
            .sink { [weak self] val in self?.isShuffleEnabled = val }
            .store(in: &cancellables)

        playbackService.$errorMessage
            .receive(on: DispatchQueue.main)
            .sink { [weak self] val in self?.errorMessage = val }
            .store(in: &cancellables)

        Publishers.CombineLatest3(
            playbackService.$currentIndex,
            playbackService.$queue,
            playbackService.$repeatMode
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] _, _, _ in
            self?.canSkipToNext = self?.playbackService.canSkipToNext ?? false
            self?.canSkipToPrevious = self?.playbackService.canSkipToPrevious ?? false
        }
        .store(in: &cancellables)

        playbackService.$currentTime
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.canSkipToPrevious = self?.playbackService.canSkipToPrevious ?? false
            }
            .store(in: &cancellables)



    }
}
