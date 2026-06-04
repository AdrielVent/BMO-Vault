import Foundation

enum PlaybackRepeatMode: String, CaseIterable, Identifiable, Sendable {
    case off
    case one
    case all

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .off:
            return "repeat"
        case .one:
            return "repeat.1"
        case .all:
            return "repeat"
        }
    }

    var title: String {
        switch self {
        case .off:
            return "Repeat Off"
        case .one:
            return "Repeat One"
        case .all:
            return "Repeat All"
        }
    }

    var isEnabled: Bool {
        self != .off
    }

    func next() -> PlaybackRepeatMode {
        switch self {
        case .off:
            return .all
        case .all:
            return .one
        case .one:
            return .off
        }
    }
}
