import AVFoundation

@MainActor
final class AudioSessionManager {
    static let shared = AudioSessionManager()

    let supportedPlaybackRates: [Float] = [0.75, 1.0, 1.25, 1.5, 2.0]

    private var isConfigured = false
    private var isActive = false

    private init() {}

    func configureForPlayback(preferredRate: Float = 1.0) throws {
        let session = AVAudioSession.sharedInstance()
        _ = normalizedPlaybackRate(preferredRate)

        if !isConfigured {
            try session.setCategory(.playback, mode: .default, options: [])
            isConfigured = true
        }

        if !isActive {
            try session.setActive(true)
            isActive = true
        }

        isConfigured = true
        isActive = true
    }

    func normalizedPlaybackRate(_ rate: Float) -> Float {
        supportedPlaybackRates.min { first, second in
            abs(first - rate) < abs(second - rate)
        } ?? 1.0
    }

    func deactivateIfPossible() {
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        isActive = false
    }
}
