import Foundation
import AVFoundation
import CoreHaptics
import UIKit

@MainActor
class BMOSoundManager: ObservableObject {
    static let shared = BMOSoundManager()
    
    private var audioPlayers: [URL: AVAudioPlayer] = [:]
    private var hapticEngine: CHHapticEngine?
    
    init() {
        prepareHaptics()
        preloadSounds()
    }
    
    // MARK: - Haptics
    private func prepareHaptics() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            hapticEngine = try CHHapticEngine()
            try hapticEngine?.start()
        } catch {
            print("Haptic engine creation error: \(error)")
        }
    }
    
    func playClick() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }
    
    func playSuccessHaptic() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }
    
    func playDeleteHaptic() {
        let generator = UIImpactFeedbackGenerator(style: .heavy)
        generator.impactOccurred()
    }
    
    func playErrorHaptic() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.error)
    }
    
    // MARK: - Sounds
    private func preloadSounds() {
        // Find all mp3 files in the bundle
        if let urls = Bundle.main.urls(forResourcesWithExtension: "mp3", subdirectory: nil) {
            for url in urls {
                do {
                    let player = try AVAudioPlayer(contentsOf: url)
                    player.volume = 0.3 // Quiet but simple to hear
                    player.prepareToPlay()
                    audioPlayers[url] = player
                } catch {
                    print("Failed to load sound \(url.lastPathComponent): \(error)")
                }
            }
        }
    }
    
    func playSound(named name: String) {
        // Attempt to find the sound in the loaded players
        let fileName = name + ".mp3"
        if let url = audioPlayers.keys.first(where: { $0.lastPathComponent.lowercased() == fileName.lowercased() }) {
            let player = audioPlayers[url]
            if player?.isPlaying == true {
                player?.stop()
                player?.currentTime = 0
            }
            player?.play()
        }
    }
}
