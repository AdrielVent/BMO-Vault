import Foundation

extension URL {
    var bmoDisplayName: String {
        deletingPathExtension().lastPathComponent
    }

    var bmoNormalizedFileExtension: String {
        pathExtension.lowercased()
    }

    var bmoIsWebURL: Bool {
        // COMPLIANCE: URL bookmarks only. This only identifies web links.
        guard let scheme = scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }
}
