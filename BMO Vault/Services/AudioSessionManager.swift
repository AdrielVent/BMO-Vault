import AVFoundation
import OSLog

/// Manages the shared `AVAudioSession` for BMO Vault.
///
/// Design principles:
///  • Category `.playback` is set **once** at process lifetime. Re-setting it
///    causes a session cycle (silence gap + possible crackling) and is avoided.
///  • Mode `.moviePlayback` disables voice processing and system EQ so our own
///    EQ tap has full control of the signal path.
///  • Options include `.allowBluetooth` + `.allowBluetoothA2DP` for reliable
///    Bluetooth headphone routing, and `.duckOthers` for podcast/video use.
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
    private let logger = Logger(subsystem: "com.adrielvent5.bmovault", category: "AudioSession")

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
                options: [.allowBluetoothHFP, .allowBluetoothA2DP, .duckOthers]
            )
            isCategorySet = true
            logger.info("[AudioSession] Category set: playback / moviePlayback / Bluetooth + duckOthers")
        }

        if !isActive {
            try session.setActive(true, options: [])
            isActive = true
            logger.info("[AudioSession] Session activated.")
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
