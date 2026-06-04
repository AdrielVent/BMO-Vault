import Foundation

struct VaultStoredFileInfo: Identifiable, Hashable, Sendable {
    var id: MediaFile.ID { media.id }
    var media: MediaFile
    var fileURL: URL
    var fileSize: Int64

    var displaySize: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }
}

struct VaultStorageReport: Sendable {
    var totalBytes: Int64
    var topFiles: [VaultStoredFileInfo]
    var missingFiles: [MediaFile]

    var displayTotalSize: String {
        ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
    }
}

actor VaultStorageManager {
    static let shared = VaultStorageManager()

    private let mediaLibrary: MediaLibrary
    private let fileManager: FileManager

    init(
        mediaLibrary: MediaLibrary = .shared,
        fileManager: FileManager = .default
    ) {
        self.mediaLibrary = mediaLibrary
        self.fileManager = fileManager
    }

    func storageReport() async throws -> VaultStorageReport {
        let snapshot = try await mediaLibrary.loadSnapshot()
        var storedFiles: [VaultStoredFileInfo] = []
        var missingFiles: [MediaFile] = []
        var totalBytes: Int64 = 0

        for media in snapshot.mediaFiles {
            let fileURL = await mediaLibrary.storedFileURL(for: media)

            guard fileManager.fileExists(atPath: fileURL.path) else {
                missingFiles.append(media)
                continue
            }

            let fileSize = (try? fileManager.bmoFileSize(at: fileURL)) ?? media.fileSize
            totalBytes += max(fileSize, 0)
            storedFiles.append(
                VaultStoredFileInfo(
                    media: media,
                    fileURL: fileURL,
                    fileSize: fileSize
                )
            )
        }

        return VaultStorageReport(
            totalBytes: totalBytes,
            topFiles: Array(storedFiles.sorted { $0.fileSize > $1.fileSize }.prefix(5)),
            missingFiles: missingFiles
        )
    }

    func deleteLocalMedia(_ mediaID: MediaFile.ID) async throws {
        try await mediaLibrary.deleteMediaFile(mediaID, removeLocalFile: true)
    }
}
