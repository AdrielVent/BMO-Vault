import AVFoundation
import OSLog

/// Manages the shared `AVAudioSession` for BMO Vault.
///
/// Design principles:
///  • Category `.playback` is set **once** at process lifetime. Re-setting it
///    causes a session cycle (silence gap + possible crackling) and is avoided.
///  • Mode `.moviePlayback` disables voice processing and system EQ so our own
///    EQ tap has full control of the signal path.
///  • The `.playback` category routes to A2DP/AirPlay automatically; passing
///    `.allowBluetoothA2DP`/`.allowAirPlay` explicitly is only legal with
///    `.playAndRecord` and causes OSStatus -50 (paramErr) here.
///  • Activation is idempotent: calling `configureForPlayback` while the session
///    is already active is a no-op, preventing sample-rate cycling.
@MainActor
final class AudioSessionManager {

    static let shared = AudioSessionManager()

    // MARK: Supported playback speeds

    let supportedPlaybackRates: [Float] = [0.75, 1.0, 1.25, 1.5, 2.0]

    // MARK: Private state

    private var isCategorySet = false
    private var isActive = false
    private var didApplyHardwarePreferences = false
    private let logger = Logger(subsystem: "com.goldengoalsoccer.bmovault", category: "AudioSession")

    private init() {}

    // MARK: Configuration

    /// Configures and activates the audio session for background media playback.
    ///
    /// Safe to call multiple times — subsequent calls are no-ops if the session
    /// is already configured and active, preventing disruptive session cycles.
    func configureForPlayback(preferredRate: Float = 1.0) throws {
        let session = AVAudioSession.sharedInstance()

        if !isCategorySet {
            // `.moviePlayback` disables voice processing and system-level EQ so
            // our MTAudioProcessingTap operates on a clean signal.
            try session.setCategory(
                .playback,
                mode: .moviePlayback,
                options: [.duckOthers]
            )
            isCategorySet = true
            logger.info("[AudioSession] Category set: playback / moviePlayback / duckOthers")
        }

        if !didApplyHardwarePreferences {
            applyHardwarePreferences(session)
        }

        if !isActive {
            try session.setActive(true, options: [])
            isActive = true
            BMOEQEngine.shared.requestRenderStateReset()
            logger.info("[AudioSession] Session activated.")
        }
    }

    private func applyHardwarePreferences(_ session: AVAudioSession) {
        do {
            try session.setPreferredIOBufferDuration(0.0232)
            didApplyHardwarePreferences = true
        } catch {
            logger.error("[AudioSession] Preferred buffer duration failed: \(error.localizedDescription, privacy: .public)")
        }

        do {
            try session.setPreferredSampleRate(48_000)
        } catch {
            logger.error("[AudioSession] Preferred sample rate failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: Deactivation

    /// Deactivates the session (e.g. when the app moves fully to background with
    /// nothing playing). Notifies other apps so music apps can resume.
    func deactivateIfPossible() {
        guard isActive else { return }
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
            isActive = false
            BMOEQEngine.shared.requestRenderStateReset()
            logger.info("[AudioSession] Session deactivated.")
        } catch {
            logger.error("[AudioSession] Deactivation failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: Utilities

    /// Returns the supported rate closest to the requested value.
    func normalizedPlaybackRate(_ rate: Float) -> Float {
        supportedPlaybackRates.min { abs($0 - rate) < abs($1 - rate) } ?? 1.0
    }
}
