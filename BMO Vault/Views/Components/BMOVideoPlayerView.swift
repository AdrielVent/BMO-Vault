import AVFoundation
import SwiftUI
import UIKit

struct BMOVideoPlayerView: View {
    let player: AVPlayer
    let title: String
    let isPlaying: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.black.opacity(0.82))

            PlayerLayerContainer(player: player)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .frame(height: 232)
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.black.opacity(0.64), lineWidth: 3)
        )
        .accessibilityElement(children: .contain)
    }
}

private struct PlayerLayerContainer: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> PlayerLayerViewController {
        let controller = PlayerLayerViewController()
        controller.player = player
        return controller
    }

    func updateUIViewController(_ uiViewController: PlayerLayerViewController, context: Context) {
        uiViewController.player = player
    }
}

private final class PlayerLayerViewController: UIViewController {
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        [.portrait, .landscapeLeft, .landscapeRight]
    }

    var player: AVPlayer? {
        get { playerView.playerLayer.player }
        set { playerView.playerLayer.player = newValue }
    }

    private var playerView: PlayerLayerView {
        view as? PlayerLayerView ?? PlayerLayerView()
    }

    override func loadView() {
        view = PlayerLayerView()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        playerView.playerLayer.player = nil
    }
}

private final class PlayerLayerView: UIView {
    override static var layerClass: AnyClass {
        AVPlayerLayer.self
    }

    var playerLayer: AVPlayerLayer {
        layer as! AVPlayerLayer
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        playerLayer.videoGravity = .resizeAspect
        backgroundColor = .black
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        playerLayer.videoGravity = .resizeAspect
        backgroundColor = .black
    }
}
