import AVFoundation

extension AVPlayer {
    func addBMOTimeObserver(
        interval: TimeInterval = 0.5,
        queue: DispatchQueue? = .main,
        using block: @escaping @Sendable (CMTime) -> Void
    ) -> Any {
        addPeriodicTimeObserver(
            forInterval: CMTime(seconds: interval, preferredTimescale: 600),
            queue: queue,
            using: block
        )
    }
}
