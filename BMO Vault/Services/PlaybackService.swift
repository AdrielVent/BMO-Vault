import AVFoundation
import Combine
import Foundation
import OSLog
import UIKit
import Observation

@Observable
@MainActor
final class PlaybackService {
    static let shared = PlaybackService()

    private(set) var currentMedia: MediaFile? {
        didSet {
            studyMarkers = currentMedia?.studyMarkers ?? []
        }
    }
    private(set) var queue: [MediaFile] = []
    private(set) var currentIndex: Int?
    private(set) var isPlaying = false
    private(set) var isAudioOnly = true
    private(set) var isStudyModeEnabled = UserDefaults.standard.bool(forKey: "bmoStudyModeEnabled")
    private(set) var studyMarkers: [MediaFile.StudyMarker] = []
    private(set) var currentTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 0
    private(set) var playbackRate: Float = 1.0
    private(set) var errorMessage: String?
    let faceStateManager = BMOFaceStateManager()
    var repeatMode: PlaybackRepeatMode = .off {
        didSet { updateNowPlaying() }
    }
    var isShuffleEnabled = false

    let player = AVPlayer()

    private let mediaLibrary: MediaLibrary
    private let audioSessionManager: AudioSessionManager
    private let nowPlayingService: NowPlayingService
    private let playbackPositionManager: PlaybackPositionManager
    private let logger = Logger(subsystem: "com.goldengoalsoccer.bmovault", category: "Playback")
    private var orderedQueue: [MediaFile] = []
    private var timeObserverToken: Any?
    private var endObserver: NSObjectProtocol?
    private var interruptionObserver: NSObjectProtocol?
    private var routeChangeObserver: NSObjectProtocol?
    private var backgroundObserver: NSObjectProtocol?
    private var terminationObserver: NSObjectProtocol?
    private var playerItemStatusObservation: AnyCancellable?
    private var activeSecurityScopedURL: URL?
    private var activePlaybackURL: URL?
    private var activeLoadID = UUID()
    private var pendingResumeTime: TimeInterval?
    private var didStartCurrentItemPlayback = false
    private var lastNowPlayingTick: TimeInterval = -.greatestFiniteMagnitude
    private var fadeTask: Task<Void, Never>?
    private var isRemoteCommandsConfigured = false
    private static let studyModeKey = "bmoStudyModeEnabled"

    private init(
        mediaLibrary: MediaLibrary = .shared,
        audioSessionManager: AudioSessionManager = .shared,
        nowPlayingService: NowPlayingService = .shared,
        playbackPositionManager: PlaybackPositionManager = .shared
    ) {
        self.mediaLibrary = mediaLibrary
        self.audioSessionManager = audioSessionManager
        self.nowPlayingService = nowPlayingService
        self.playbackPositionManager = playbackPositionManager

        if let speedStr = UserDefaults.standard.string(forKey: "defaultSpeed"),
           let speed = Float(speedStr.replacingOccurrences(of: "x", with: "")) {
            self.playbackRate = speed
        }

        player.automaticallyWaitsToMinimizeStalling = true
        addTimeObserver()
        addPlaybackObservers()
    }
    
    /// Ensures the audio session is active before the first play command.
    /// Called lazily by `startReadyItemPlayback`; safe to call multiple times.
    private func ensureAudioSessionActive() throws {
        try audioSessionManager.configureForPlayback(preferredRate: playbackRate)
    }

    var canSkipToNext: Bool {
        guard !queue.isEmpty, let currentIndex else { return false }
        return repeatMode == .all || currentIndex < queue.count - 1
    }

    var canSkipToPrevious: Bool {
        guard !queue.isEmpty, let currentIndex else { return false }
        return currentTime > 5 || repeatMode == .all || currentIndex > 0
    }

    var supportedPlaybackRates: [Float] {
        audioSessionManager.supportedPlaybackRates
    }

    func play(media: MediaFile, in mediaQueue: [MediaFile]) {
        Task {
            await load(media: media, in: mediaQueue, autoplay: true)
        }
    }

    func prepare(media: MediaFile, in mediaQueue: [MediaFile]) {
        Task {
            await load(media: media, in: mediaQueue, autoplay: false)
        }
    }

    func play() {
        guard let currentItem = player.currentItem else { return }

        guard currentItem.status == .readyToPlay else {
            if currentItem.status == .failed {
                handlePlayerItemFailure(currentItem, fileURL: activePlaybackURL)
            } else {
                errorMessage = "BMO is still preparing this file."
            }

            return
        }

        do {
            try ensureAudioSessionActive()
            cancelFadeIfNeeded()
            player.playImmediately(atRate: playbackRate)
            
            // No secondary audio engine to start for Audio-Only mode.
            // AVPlayer simply continues playing standard audio.
            
            player.volume = 1
            isPlaying = true
            errorMessage = nil
            updateNowPlaying()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func pause() {
        player.pause()
        isPlaying = false
        persistCurrentPosition()
        updateNowPlaying()
    }

    func togglePlayPause() {
        isPlaying ? pause() : play()
    }

    func seek(to seconds: TimeInterval) {
        guard seconds.isFinite else { return }

        let clampedSeconds = min(max(seconds, 0), max(duration, 0))
        currentTime = clampedSeconds
        BMOEQEngine.shared.requestRenderStateReset()

        player.seek(
            to: CMTime(seconds: clampedSeconds, preferredTimescale: 600),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        ) { _ in
            Task { @MainActor in
                BMOEQEngine.shared.requestRenderStateReset()
            }
        }
        updateNowPlaying()
    }

    func setStudyModeEnabled(_ isEnabled: Bool) {
        guard isStudyModeEnabled != isEnabled else { return }
        isStudyModeEnabled = isEnabled
        UserDefaults.standard.set(isEnabled, forKey: Self.studyModeKey)
    }

    func toggleStudyMode() {
        setStudyModeEnabled(!isStudyModeEnabled)
    }

    func addStudyMarker(text: String? = nil, kind: MediaFile.StudyMarker.MarkerKind = .bookmark) async {
        guard let mediaID = currentMedia?.id else { return }

        let timestamp = min(max(currentTime, 0), max(duration, 0))
        let trimmedText = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let markerText = trimmedText.isEmpty ? "Marker \(Self.studyMarkerTimestampText(timestamp))" : trimmedText

        do {
            let updatedMedia = try await mediaLibrary.addStudyMarker(
                text: markerText,
                timestamp: timestamp,
                kind: kind,
                for: mediaID
            )
            replaceMediaInQueues(updatedMedia)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeStudyMarker(_ markerID: MediaFile.StudyMarker.ID) async {
        guard let mediaID = currentMedia?.id else { return }

        do {
            let updatedMedia = try await mediaLibrary.removeStudyMarker(markerID, for: mediaID)
            replaceMediaInQueues(updatedMedia)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func seek(to marker: MediaFile.StudyMarker) {
        seek(to: marker.timestamp)
    }

    func setPlaybackRate(_ rate: Float) {
        let normalizedRate = audioSessionManager.normalizedPlaybackRate(rate)
        playbackRate = normalizedRate
        
        let rateString = rate == 1.0 ? "1.0x" : (rate.truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.1fx", rate) : String(format: "%.2fx", rate))
        UserDefaults.standard.set(rateString, forKey: "defaultSpeed")

        if isPlaying {
            player.rate = normalizedRate
        }

        updateNowPlaying()
    }

    func skipForward(seconds: TimeInterval = 15) {
        seek(to: currentTime + seconds)
    }

    func skipBackward() {
        let newTime = max(0, currentTime - 15)
        seek(to: newTime)
    }

    func skipToNext() {
        guard !queue.isEmpty else { return }

        if repeatMode == .one {
            seek(to: 0)
            play()
            return
        }

        guard let currentIndex else { return }
        let nextIndex: Int

        if currentIndex < queue.count - 1 {
            nextIndex = currentIndex + 1
        } else if repeatMode == .all {
            nextIndex = 0
        } else {
            pause()
            return
        }

        Task {
            await load(index: nextIndex, autoplay: true)
        }
    }

    func skipToPrevious() {
        guard !queue.isEmpty else { return }

        if currentTime > 5 {
            seek(to: 0)
            return
        }

        guard let currentIndex else { return }
        let previousIndex: Int

        if currentIndex > 0 {
            previousIndex = currentIndex - 1
        } else if repeatMode == .all {
            previousIndex = max(queue.count - 1, 0)
        } else {
            seek(to: 0)
            return
        }

        Task {
            await load(index: previousIndex, autoplay: true)
        }
    }

    func toggleRepeatMode() {
        repeatMode = repeatMode.next()
    }

    func toggleShuffle() {
        guard let currentMedia else {
            isShuffleEnabled.toggle()
            return
        }

        isShuffleEnabled.toggle()

        if isShuffleEnabled {
            let remainingItems = queue.filter { $0.id != currentMedia.id }.shuffled()
            queue = [currentMedia] + remainingItems
            currentIndex = 0
        } else {
            queue = orderedQueue.isEmpty ? queue : orderedQueue
            currentIndex = queue.firstIndex { $0.id == currentMedia.id }
        }

        updateNowPlaying()
    }

    func applyLibraryUpdate(_ media: MediaFile) {
        replaceMediaInQueues(media)
        updateNowPlaying()
    }

    func setAudioOnly(_ isEnabled: Bool) {
        guard currentMedia?.isVideo == true else {
            isAudioOnly = true
            updateNowPlaying()
            return
        }

        isAudioOnly = isEnabled
        let preference: MediaFile.PlaybackPreference = isEnabled ? .audioOnly : .fullMedia

        if var media = currentMedia {
            media.playbackPreference = preference
            replaceMediaInQueues(media)
        }

        if let mediaID = currentMedia?.id {
            Task { @MainActor in
                if let updatedMedia = try? await mediaLibrary.setPlaybackPreference(preference, for: mediaID) {
                    replaceMediaInQueues(updatedMedia)
                }
            }
        }
        
        // Volume is always 1; video layer visibility is handled by the UI layer.

        updateNowPlaying()
    }

    func fadeOutAndPause(duration: TimeInterval = 5) {
        fadeTask?.cancel()

        fadeTask = Task { @MainActor in
            let originalVolume = player.volume
            let stepCount = 12
            let stepDelay = max(duration / Double(stepCount), 0.1)

            for step in 1...stepCount {
                guard !Task.isCancelled else {
                    player.volume = originalVolume
                    return
                }

                try? await Task.sleep(nanoseconds: UInt64(stepDelay * 1_000_000_000))
                let progress = Float(step) / Float(stepCount)
                player.volume = max(0, originalVolume * (1 - progress))
            }

            pause()
            player.volume = originalVolume
        }
    }

    private func load(media: MediaFile, in mediaQueue: [MediaFile], autoplay: Bool) async {
        let resolvedQueue = mediaQueue.isEmpty ? [media] : mediaQueue
        orderedQueue = resolvedQueue
        queue = isShuffleEnabled
            ? [media] + resolvedQueue.filter { $0.id != media.id }.shuffled()
            : resolvedQueue

        currentIndex = queue.firstIndex { $0.id == media.id } ?? 0
        await loadCurrentItem(autoplay: autoplay)
    }

    private func load(index: Int, autoplay: Bool) async {
        guard queue.indices.contains(index) else { return }
        currentIndex = index
        await loadCurrentItem(autoplay: autoplay)
    }

    private func loadCurrentItem(autoplay: Bool) async {
        guard let currentIndex, queue.indices.contains(currentIndex) else { return }

        let loadID = UUID()
        activeLoadID = loadID

        var media = queue[currentIndex]
        let fileURL = await mediaLibrary.storedFileURL(for: media).standardizedFileURL

        clearCurrentPlayerItem()
        beginSecurityScopedAccessIfAvailable(for: fileURL)
        activePlaybackURL = fileURL

        guard activeLoadID == loadID else { return }

        let fileValidation = validatePlayableFile(at: fileURL)

        guard fileValidation.exists else {
            currentMedia = media
            duration = media.duration
            currentTime = 0
            errorMessage = "BMO could not find this file. Please re-import it into the Vault."
            stopSecurityScopedAccessIfNeeded()
            return
        }

        guard fileValidation.isRegularFile, fileValidation.isReadable, fileValidation.fileSize > 0 else {
            currentMedia = media
            duration = media.duration
            currentTime = 0
            errorMessage = "BMO could not read this vault file. Please re-import it."
            stopSecurityScopedAccessIfNeeded()
            return
        }

        let asset = AVURLAsset(url: fileURL)
        let loadedDuration: TimeInterval

        do {
            let isPlayable = try await asset.load(.isPlayable)

            guard isPlayable else {
                logPlaybackFailure(
                    message: "Asset reported not playable",
                    error: nil,
                    fileURL: fileURL
                )
                currentMedia = media
                duration = media.duration
                currentTime = 0
                errorMessage = "BMO could not play this format. Try re-importing the file, or use MP3, M4A, AAC, WAV, MP4, or MOV."
                stopSecurityScopedAccessIfNeeded()
                return
            }

            let assetDuration = try await asset.load(.duration)
            loadedDuration = assetDuration.bmoFiniteSeconds ?? media.duration
        } catch {
            logPlaybackFailure(
                message: "Asset preparation failed",
                error: error,
                fileURL: fileURL
            )
            currentMedia = media
            duration = media.duration
            currentTime = 0
            errorMessage = "BMO could not prepare this file. Please re-import it into the Vault."
            stopSecurityScopedAccessIfNeeded()
            return
        }

        guard activeLoadID == loadID,
              let liveIndex = self.currentIndex,
              queue.indices.contains(liveIndex),
              queue[liveIndex].id == media.id else {
            return
        }

        if autoplay,
           let updatedMedia = try? await mediaLibrary.recordPlayback(for: media.id) {
            media = updatedMedia
            queue[liveIndex] = updatedMedia

            if let orderedIndex = orderedQueue.firstIndex(where: { $0.id == updatedMedia.id }) {
                orderedQueue[orderedIndex] = updatedMedia
            }
        }

        currentMedia = media
        duration = loadedDuration
        let resumeTime = await playbackPositionManager.position(for: media.id)
        pendingResumeTime = resumeTime
        currentTime = resumeTime ?? 0
        isAudioOnly = media.isVideo ? media.playbackPreference == .audioOnly : true
        errorMessage = nil
        didStartCurrentItemPlayback = false

        let playerItem = AVPlayerItem(asset: asset)
        cancelFadeIfNeeded()
        // Attach real-time EQ tap before the item becomes current so the
        // audioMix is installed while AVPlayer picks up the item.
        BMOEQEngine.shared.attach(to: playerItem)
        player.replaceCurrentItem(with: playerItem)
        observeStatus(of: playerItem, media: media, fileURL: fileURL, autoplay: autoplay, loadID: loadID)
        ensureRemoteCommandsConfigured()
        updateNowPlaying()
    }

    private func observeStatus(
        of playerItem: AVPlayerItem,
        media: MediaFile,
        fileURL: URL,
        autoplay: Bool,
        loadID: UUID
    ) {
        playerItemStatusObservation = playerItem.publisher(for: \.status)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard let self,
                      self.activeLoadID == loadID,
                      let currentItem = self.player.currentItem,
                      playerItem === currentItem else {
                    return
                }

                self.handlePlayerItemStatus(
                    playerItem,
                    media: media,
                    fileURL: fileURL,
                    autoplay: autoplay,
                    loadID: loadID
                )
            }
    }

    private func handlePlayerItemStatus(
        _ playerItem: AVPlayerItem,
        media: MediaFile,
        fileURL: URL,
        autoplay: Bool,
        loadID: UUID
    ) {
        guard activeLoadID == loadID else { return }

        switch playerItem.status {
        case .unknown:
            break
        case .readyToPlay:
            if let seconds = playerItem.duration.bmoFiniteSeconds {
                duration = seconds
            }

            errorMessage = nil

            guard autoplay, !didStartCurrentItemPlayback else {
                isPlaying = false
                updateNowPlaying()
                return
            }

            didStartCurrentItemPlayback = true

            if let pendingResumeTime,
               pendingResumeTime > 1,
               pendingResumeTime < max(duration - 3, 1) {
                self.pendingResumeTime = nil
                currentTime = pendingResumeTime

                player.seek(
                    to: CMTime(seconds: pendingResumeTime, preferredTimescale: 600),
                    toleranceBefore: .zero,
                    toleranceAfter: .zero
                ) { [weak self] _ in
                    Task { @MainActor in
                        guard let self, self.activeLoadID == loadID else { return }
                        self.startReadyItemPlayback(fileURL: fileURL)
                    }
                }
            } else {
                pendingResumeTime = nil
                startReadyItemPlayback(fileURL: fileURL)
            }
        case .failed:
            handlePlayerItemFailure(playerItem, fileURL: fileURL)
        @unknown default:
            errorMessage = "BMO could not play this file."
            isPlaying = false
            updateNowPlaying()
        }
    }

    private func replaceMediaInQueues(_ media: MediaFile) {
        if currentMedia?.id == media.id {
            currentMedia = media
        }

        if let queueIndex = queue.firstIndex(where: { $0.id == media.id }) {
            queue[queueIndex] = media
        }

        if let orderedIndex = orderedQueue.firstIndex(where: { $0.id == media.id }) {
            orderedQueue[orderedIndex] = media
        }
    }

    private func cancelFadeIfNeeded() {
        guard fadeTask != nil else { return }
        fadeTask?.cancel()
        fadeTask = nil
        player.volume = 1
    }

    private func clearCurrentPlayerItem() {
        persistCurrentPosition()
        playerItemStatusObservation = nil
        didStartCurrentItemPlayback = false
        pendingResumeTime = nil
        activePlaybackURL = nil
        player.pause()
        // Detach EQ tap before clearing the item.
        BMOEQEngine.shared.attach(to: nil)
        player.replaceCurrentItem(with: nil)
        isPlaying = false
        stopSecurityScopedAccessIfNeeded()

        Task {
            await BMOLiveActivityManager.shared.stopActivity()
        }
    }

    func stopPlaybackIfCurrentMediaDeleted(_ mediaID: UUID) {
        if currentMedia?.id == mediaID {
            clearCurrentPlayerItem()
            currentMedia = nil
            queue = []
            orderedQueue = []
            currentIndex = 0
            updateNowPlaying()
        }
    }

    private func beginSecurityScopedAccessIfAvailable(for fileURL: URL) {
        guard fileURL.startAccessingSecurityScopedResource() else { return }
        activeSecurityScopedURL = fileURL
    }

    private func stopSecurityScopedAccessIfNeeded() {
        activeSecurityScopedURL?.stopAccessingSecurityScopedResource()
        activeSecurityScopedURL = nil
    }

    private func validatePlayableFile(at fileURL: URL) -> PlayableFileValidation {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return PlayableFileValidation(
                exists: false,
                isRegularFile: false,
                isReadable: false,
                fileSize: 0
            )
        }

        do {
            let values = try fileURL.resourceValues(forKeys: [.isRegularFileKey, .isReadableKey, .fileSizeKey])
            return PlayableFileValidation(
                exists: true,
                isRegularFile: values.isRegularFile == true,
                isReadable: values.isReadable == true,
                fileSize: Int64(values.fileSize ?? 0)
            )
        } catch {
            logger.error("Vault file validation failed. error=\(error.localizedDescription, privacy: .public) path=\(fileURL.path, privacy: .public)")
            return PlayableFileValidation(
                exists: true,
                isRegularFile: false,
                isReadable: false,
                fileSize: 0
            )
        }
    }

    private func handlePlayerItemFailure(_ playerItem: AVPlayerItem, fileURL: URL?) {
        logPlaybackFailure(
            message: "Player item failed",
            error: playerItem.error,
            fileURL: fileURL
        )
        isPlaying = false
        errorMessage = "BMO could not play this file. Please re-import it into the Vault."
        stopSecurityScopedAccessIfNeeded()
        updateNowPlaying()
    }

    private func logPlaybackFailure(message: String, error: Error?, fileURL: URL?) {
        let exists: Bool
        let path: String

        if let fileURL {
            exists = FileManager.default.fileExists(atPath: fileURL.path)
            path = fileURL.path
        } else {
            exists = false
            path = "unknown"
        }

        logger.error(
            "\(message, privacy: .public). error=\(error?.localizedDescription ?? "nil", privacy: .public) fileExists=\(exists, privacy: .public) path=\(path, privacy: .public)"
        )
    }

    private func handlePlaybackEnded() {
        guard let media = currentMedia else { return }

        if repeatMode == .one {
            Task {
                await playbackPositionManager.clearPosition(for: media.id)
            }
            seek(to: 0)
            play()
        } else if canSkipToNext {
            Task {
                await playbackPositionManager.clearPosition(for: media.id)
            }
            skipToNext()
        } else {
            isPlaying = false
            currentTime = duration
            Task {
                await playbackPositionManager.clearPosition(for: media.id)
                await BMOLiveActivityManager.shared.stopActivity()
            }
            stopSecurityScopedAccessIfNeeded()
            updateNowPlaying()
        }
    }


    private func addTimeObserver() {
        timeObserverToken = player.addBMOTimeObserver(interval: 0.5) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }

                let seconds = time.seconds

                if seconds.isFinite, seconds >= 0 {
                    self.currentTime = seconds
                }

                if let itemDuration = self.player.currentItem?.duration.seconds,
                   itemDuration.isFinite,
                   itemDuration > 0 {
                    self.duration = itemDuration
                }

                if abs(seconds - self.lastNowPlayingTick) >= 1 {
                    self.lastNowPlayingTick = seconds
                    self.updateNowPlaying()
                }
            }
        }
    }

    private func addPlaybackObservers() {
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let endedItem = notification.object as? AVPlayerItem

            Task { @MainActor in
                guard let self,
                      let endedItem,
                      endedItem == self.player.currentItem else {
                    return
                }

                self.handlePlaybackEnded()
            }
        }

        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            let typeValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let optionsValue = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt

            Task { @MainActor in
                self?.handleAudioSessionInterruption(typeValue: typeValue, optionsValue: optionsValue)
            }
        }

        routeChangeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            let reasonValue = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt

            Task { @MainActor in
                self?.handleAudioRouteChange(reasonValue: reasonValue)
            }
        }

        backgroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.persistCurrentPosition()
            }
        }

        terminationObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.persistCurrentPosition()
            }
        }
    }

    private func handleAudioSessionInterruption(typeValue: UInt?, optionsValue: UInt?) {
        guard let typeValue,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }

        switch type {
        case .began:
            persistCurrentPosition()
            BMOEQEngine.shared.requestRenderStateReset()
            pause()
        case .ended:
            BMOEQEngine.shared.requestRenderStateReset()
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue ?? 0)

            if options.contains(.shouldResume) {
                play()
            }
        @unknown default:
            break
        }
    }

    private func handleAudioRouteChange(reasonValue _: UInt?) {
        BMOEQEngine.shared.requestRenderStateReset()

        guard isPlaying else { return }

        do {
            try ensureAudioSessionActive()
            player.rate = playbackRate
        } catch {
            errorMessage = error.localizedDescription
            isPlaying = false
            updateNowPlaying()
        }
    }

    private func ensureRemoteCommandsConfigured() {
        guard !isRemoteCommandsConfigured else { return }
        do {
            try ensureAudioSessionActive()
            logger.info("Audio session configured successfully for remote commands.")
        } catch {
            logger.error("Failed to configure audio session for remote commands: \(error.localizedDescription)")
        }
        configureRemoteCommands()
        isRemoteCommandsConfigured = true
    }

    private func configureRemoteCommands() {
        nowPlayingService.configureRemoteCommands(
            handlers: NowPlayingRemoteCommandHandlers(
                play: { [weak self] in self?.play() },
                pause: { [weak self] in self?.pause() },
                togglePlayPause: { [weak self] in self?.togglePlayPause() },
                nextTrack: { [weak self] in self?.skipToNext() },
                previousTrack: { [weak self] in self?.skipToPrevious() },
                skipForward: { [weak self] in self?.skipForward() },
                skipBackward: { [weak self] in self?.skipBackward() },
                changePlaybackPosition: { [weak self] position in self?.seek(to: position) }
            )
        )
    }

    private func updateNowPlaying() {
        // Live Activity updates must not be gated behind remote-command setup.
        updateLiveActivity()

        guard isRemoteCommandsConfigured else { return }
        nowPlayingService.update(
            media: currentMedia,
            elapsedTime: currentTime,
            duration: duration,
            isPlaying: isPlaying,
            isAudioOnly: isAudioOnly,
            playbackRate: playbackRate,
            canSkipToNext: canSkipToNext,
            canSkipToPrevious: canSkipToPrevious
        )
    }

    private func updateLiveActivity() {
        guard let media = currentMedia else { return }
        guard isPlaying || didStartCurrentItemPlayback else { return }

        BMOLiveActivityManager.shared.updateActivity(
            title: media.displayTitle,
            artist: media.displayArtist,
            elapsedTime: currentTime,
            duration: duration,
            isPlaying: isPlaying
        )
    }

    private static func studyMarkerTimestampText(_ value: TimeInterval) -> String {
        guard value.isFinite, value > 0 else { return "0:00" }
        let totalSeconds = Int(value.rounded())
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }

        return String(format: "%d:%02d", minutes, seconds)
    }

    private func startReadyItemPlayback(fileURL: URL) {
        do {
            try ensureAudioSessionActive()
            cancelFadeIfNeeded()
            player.volume = 1
            player.playImmediately(atRate: playbackRate)
            isPlaying = true
            updateNowPlaying()
        } catch {
            logPlaybackFailure(message: "Audio session setup failed", error: error, fileURL: fileURL)
            errorMessage = "BMO could not start background audio. Please try again."
            isPlaying = false
            updateNowPlaying()
        }
    }

    private func persistCurrentPosition() {
        guard let media = currentMedia else { return }
        let seconds = currentTime
        let resolvedDuration = duration

        Task {
            await playbackPositionManager.savePosition(
                seconds,
                duration: resolvedDuration,
                for: media.id
            )
        }
    }
}

private struct PlayableFileValidation {
    var exists: Bool
    var isRegularFile: Bool
    var isReadable: Bool
    var fileSize: Int64
}

private extension CMTime {
    var bmoFiniteSeconds: TimeInterval? {
        guard isNumeric, seconds.isFinite, seconds > 0 else { return nil }
        return seconds
    }
}
