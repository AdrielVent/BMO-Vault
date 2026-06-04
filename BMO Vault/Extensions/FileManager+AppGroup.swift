import Foundation

extension FileManager {
    static let bmoAppGroupIdentifier = "group.com.bmovault.shared"

    var bmoAppGroupContainerURL: URL? {
        containerURL(forSecurityApplicationGroupIdentifier: Self.bmoAppGroupIdentifier)
    }

    var bmoDocumentsDirectory: URL {
        urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    func bmoEnsureDirectoryExists(at url: URL) throws {
        var isDirectory: ObjCBool = false

        if fileExists(atPath: url.path, isDirectory: &isDirectory) {
            guard isDirectory.boolValue else {
                throw CocoaError(.fileWriteFileExists)
            }

            return
        }

        try createDirectory(at: url, withIntermediateDirectories: true)
    }

    func bmoEnsureParentDirectoryExists(for url: URL) throws {
        try bmoEnsureDirectoryExists(at: url.deletingLastPathComponent())
    }

    func bmoFileSize(at url: URL) throws -> Int64 {
        let values = try url.resourceValues(forKeys: [.fileSizeKey])
        return Int64(values.fileSize ?? 0)
    }
}
