import AVFoundation
import CoreHaptics
import OSLog
import UIKit

/// Manages UI sound effects and haptic feedback for BMO Vault.
@MainActor
final class BMOSoundManager: ObservableObject {
    static let shared = BMOSoundManager()

    private var audioPlayers: [URL: AVAudioPlayer] = [:]
    private var hapticEngine: CHHapticEngine?
    private let logger = Logger(subsystem: "com.goldengoalsoccer.bmovault", category: "Sound")

    private init() {
        prepareHaptics()
        preloadSounds()
    }

    // MARK: Haptics

    private func prepareHaptics() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            hapticEngine = try CHHapticEngine()
            try hapticEngine?.start()
        } catch {
            logger.error("Haptic engine creation error: \(error.localizedDescription, privacy: .public)")
        }
    }

    func playClick() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func playSuccessHaptic() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    func playDeleteHaptic() {
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
    }

    func playErrorHaptic() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    // MARK: Sounds

    private func preloadSounds() {
        guard let urls = Bundle.main.urls(forResourcesWithExtension: "mp3", subdirectory: nil) else { return }
        for url in urls {
            do {
                let player = try AVAudioPlayer(contentsOf: url)
                player.volume = 0.3
                player.prepareToPlay()
                audioPlayers[url] = player
            } catch {
                logger.error("Failed to load sound \(url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    func playSound(named name: String) {
        let fileName = name.lowercased() + ".mp3"
        guard let url = audioPlayers.keys.first(where: { $0.lastPathComponent.lowercased() == fileName }),
              let player = audioPlayers[url] else { return }
        if player.isPlaying {
            player.stop()
            player.currentTime = 0
        }
        player.play()
    }
}
