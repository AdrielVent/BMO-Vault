import SwiftUI

struct SpinningVinylView: View {
    let artworkData: Data?
    let isPlaying: Bool
    
    @Environment(\.scenePhase) private var scenePhase
    @State private var isSpinning: Bool = false
    @State private var isVisible: Bool = false
    @State private var uiImage: UIImage? = nil
    
    private var shouldSpin: Bool {
        isPlaying && isVisible && scenePhase == .active
    }
    
    var body: some View {
        ZStack {
            // Vinyl Record
            ZStack {
                Circle()
                    .fill(Color.black)
                    .frame(width: 250, height: 250)
                    .shadow(color: .black.opacity(0.5), radius: 10, x: 0, y: 5)
                
                // Vinyl grooves
                ForEach(0..<4) { index in
                    Circle()
                        .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
                        .frame(width: 250 - CGFloat(index * 20), height: 250 - CGFloat(index * 20))
                }
                
                // Album Art
                if let uiImage {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 100, height: 100)
                        .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color.bmoActionBlue)
                        .frame(width: 100, height: 100)
                        .overlay(
                            Image(systemName: "music.note")
                                .font(.largeTitle)
                                .foregroundStyle(.white)
                        )
                }
                
                // Center hole
                Circle()
                    .fill(Color.black)
                    .frame(width: 20, height: 20)
            }
            .rotationEffect(.degrees(isSpinning ? 360000 : 0))
            .animation(isSpinning ? .linear(duration: 2000).repeatForever(autoreverses: false) : nil, value: isSpinning)
            .onTapGesture {
                BMOSoundManager.shared.playClick()
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
            .onChange(of: shouldSpin) { _, spin in
                isSpinning = spin
            }
            .task(id: artworkData) {
                if let data = artworkData, let img = UIImage(data: data) {
                    await MainActor.run { self.uiImage = img }
                } else {
                    await MainActor.run { self.uiImage = nil }
                }
            }
            .onAppear {
                isVisible = true
                isSpinning = shouldSpin
            }
            .onDisappear {
                isVisible = false
                isSpinning = false
            }
        }
    }
}
