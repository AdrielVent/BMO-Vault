import CryptoKit
import Foundation
import UniformTypeIdentifiers

enum MediaLibraryError: LocalizedError, Sendable {
    case unsupportedFileType(String)
    case missingSourceFile(String)
    case cannotCreateStorage(URL)
    case cannotHashFile(String)
    case missingMedia
    case missingPlaylist
    case missingTag
    case missingBookmark
    case copyFailed(String)
    case emptyName(String)
    case duplicateName(String)
    case metadataResolverUnavailable

    var errorDescription: String? {
        switch self {
        case .unsupportedFileType(let fileExtension):
            return "\(fileExtension.uppercased()) is not supported."
        case .missingSourceFile(let filename):
            return "\(filename) could not be found."
        case .cannotCreateStorage(let url):
            return "Could not create storage at \(url.lastPathComponent)."
        case .cannotHashFile(let filename):
            return "Could not verify \(filename)."
        case .missingMedia:
            return "That media item is no longer in the vault."
        case .missingPlaylist:
            return "That playlist is no longer available."
        case .missingTag:
            return "That tag is no longer available."
        case .missingBookmark:
            return "That bookmark is no longer available."
        case .copyFailed(let filename):
            return "BMO could not safely copy \(filename) into the vault. Please try importing it again."
        case .emptyName(let item):
            return "\(item) needs a name."
        case .duplicateName(let name):
            return "\(name) already exists."
        case .metadataResolverUnavailable:
            return "Local Provisioning Only: terminal metadata resolvers are unavailable on this device."
        }
    }
}

actor MediaLibrary {
    static let shared = MediaLibrary()

    private let fileManager: FileManager
    private let metadataService: MetadataService
    private let supportedFileExtensions: Set<String> = ["mp3", "m4a", "aac", "wav", "mp4", "mov"]

    private init(
        fileManager: FileManager = .default,
        metadataService: MetadataService = MetadataService()
    ) {
        self.fileManager = fileManager
        self.metadataService = metadataService
    }

    private var preferredStorageDirectory: URL {
        if let appGroupURL = fileManager.bmoAppGroupContainerURL {
            return appGroupURL.appendingPathComponent("Media", isDirectory: true)
        }

        return fileManager.bmoDocumentsDirectory.appendingPathComponent("Media", isDirectory: true)
    }

    private var metadataStoreURL: URL {
        if let appGroupURL = fileManager.bmoAppGroupContainerURL {
            return appGroupURL.appendingPathComponent("Library/library.json")
        }

        return fileManager.bmoDocumentsDirectory.appendingPathComponent("Library/library.json")
    }

    func loadSnapshot() throws -> LibrarySnapshot {
        try ensureStorageExists()

        guard fileManager.fileExists(atPath: metadataStoreURL.path) else {
            return .empty
        }

        let data = try Data(contentsOf: metadataStoreURL)
        return try makeDecoder().decode(LibrarySnapshot.self, from: data)
    }

    func saveSnapshot(_ snapshot: LibrarySnapshot) throws {
        try ensureStorageExists()

        var updatedSnapshot = snapshot
        updatedSnapshot.updatedAt = Date()

        let data = try makeEncoder().encode(updatedSnapshot)
        try data.write(to: metadataStoreURL, options: [.atomic])
    }

    func importMedia(from sourceURLs: [URL]) async -> MediaImportReport {
        var report = MediaImportReport()
        var snapshot: LibrarySnapshot

        do {
            snapshot = try loadSnapshot()
        } catch {
            return MediaImportReport(
                failures: [
                    MediaImportFailure(sourceName: "Library", reason: error.localizedDescription)
                ]
            )
        }

        for sourceURL in sourceURLs {

            do {
                let importedFile = try await importSingleMediaFile(
                    from: sourceURL,
                    into: &snapshot
                )

                switch importedFile {
                case .imported(let mediaFile):
                    report.imported.append(mediaFile)
                case .duplicate(let mediaFile):
                    report.duplicates.append(mediaFile)
                }
            } catch {
                report.failures.append(
                    MediaImportFailure(
                        sourceName: sourceURL.lastPathComponent,
                        reason: error.localizedDescription
                    )
                )
            }
        }

        if !report.imported.isEmpty {
            do {
                try saveSnapshot(snapshot)
            } catch {
                report.failures.append(
                    MediaImportFailure(sourceName: "Library", reason: error.localizedDescription)
                )
            }
        }

        return report
    }

    func storedFileURL(for mediaFile: MediaFile) -> URL {
        preferredStorageDirectory.appendingPathComponent(mediaFile.storedFilename, isDirectory: false)
    }

    func resolveMetadataObject(
        executableName: String,
        arguments: [String]
    ) async throws -> String {
        let resolverURL = URL(fileURLWithPath: "/usr/local/bin")
            .appendingPathComponent(executableName, isDirectory: false)

        // COMPLIANCE: Generic local metadata resolver only. Do not pass remote
        // URLs here; web URLs stay Open Online bookmarks and are not provisioned.
        do {
            return try await UtilityBridge.runLocalTool(
                cmd: resolverURL.path,
                args: arguments
            )
        } catch UtilityBridgeError.localProvisioningOnly {
            throw MediaLibraryError.metadataResolverUnavailable
        }
    }

    @discardableResult
    func recordPlayback(for mediaID: MediaFile.ID) throws -> MediaFile {
        try updateMedia(id: mediaID) { mediaFile in
            mediaFile.lastPlayedAt = Date()
            mediaFile.playCount += 1
        }
    }

    @discardableResult
    func setFavorite(_ isFavorite: Bool, for mediaID: MediaFile.ID) throws -> MediaFile {
        try updateMedia(id: mediaID) { mediaFile in
            mediaFile.isFavorite = isFavorite
        }
    }

    @discardableResult
    func setHiddenFromMemory(_ isHidden: Bool, for mediaID: MediaFile.ID) throws -> MediaFile {
        try updateMedia(id: mediaID) { mediaFile in
            mediaFile.isHiddenFromMemory = isHidden
        }
    }

    @discardableResult
    func setPlaybackPreference(_ preference: MediaFile.PlaybackPreference, for mediaID: MediaFile.ID) throws -> MediaFile {
        try updateMedia(id: mediaID) { mediaFile in
            mediaFile.playbackPreference = preference
        }
    }

    @discardableResult
    func addStudyMarker(
        text: String,
        timestamp: TimeInterval,
        kind: MediaFile.StudyMarker.MarkerKind = .note,
        for mediaID: MediaFile.ID
    ) throws -> MediaFile {
        let trimmedText = normalizedName(text)

        guard !trimmedText.isEmpty else {
            throw MediaLibraryError.emptyName("Study note")
        }

        return try updateMedia(id: mediaID) { mediaFile in
            let marker = MediaFile.StudyMarker(
                timestamp: timestamp,
                text: trimmedText,
                kind: kind
            )
            mediaFile.studyMarkers.append(marker)
            mediaFile.studyMarkers.sort { $0.timestamp < $1.timestamp }
        }
    }

    @discardableResult
    func updateMediaMetadata(
        id mediaID: MediaFile.ID,
        title: String? = nil,
        artist: String? = nil,
        albumTitle: String? = nil,
        artworkData: Data? = nil
    ) throws -> MediaFile {
        return try updateMedia(id: mediaID) { media in
            if let title = title { media.title = title }
            if let artist = artist { media.artist = artist }
            if let albumTitle = albumTitle { media.albumTitle = albumTitle }
            if let artworkData = artworkData { media.artworkData = artworkData }
        }
    }

    func removeStudyMarker(_ markerID: MediaFile.StudyMarker.ID, for mediaID: MediaFile.ID) throws -> MediaFile {
        try updateMedia(id: mediaID) { mediaFile in
            mediaFile.studyMarkers.removeAll { $0.id == markerID }
        }
    }

    func deleteMediaFile(_ mediaID: MediaFile.ID, removeLocalFile: Bool = true) throws {
        var snapshot = try loadSnapshot()

        guard let mediaIndex = snapshot.mediaFiles.firstIndex(where: { $0.id == mediaID }) else {
            throw MediaLibraryError.missingMedia
        }

        let media = snapshot.mediaFiles.remove(at: mediaIndex)

        for playlistIndex in snapshot.playlists.indices {
            snapshot.playlists[playlistIndex].mediaIDs.removeAll { $0 == mediaID }
            snapshot.playlists[playlistIndex].updatedAt = Date()
        }

        if removeLocalFile {
            let fileURL = storedFileURL(for: media)

            if fileManager.fileExists(atPath: fileURL.path) {
                try fileManager.removeItem(at: fileURL)
            }
        }

        try saveSnapshot(snapshot)
    }

    @discardableResult
    func setTag(_ tagID: Tag.ID, isAssigned: Bool, for mediaID: MediaFile.ID) throws -> MediaFile {
        var snapshot = try loadSnapshot()

        guard let mediaIndex = snapshot.mediaFiles.firstIndex(where: { $0.id == mediaID }) else {
            throw MediaLibraryError.missingMedia
        }

        if isAssigned, !snapshot.tags.contains(where: { $0.id == tagID }) {
            throw MediaLibraryError.missingTag
        }

        if isAssigned {
            if !snapshot.mediaFiles[mediaIndex].tagIDs.contains(tagID) {
                snapshot.mediaFiles[mediaIndex].tagIDs.append(tagID)
            }
        } else {
            snapshot.mediaFiles[mediaIndex].tagIDs.removeAll { $0 == tagID }
        }

        let updatedMedia = snapshot.mediaFiles[mediaIndex]
        try saveSnapshot(snapshot)
        return updatedMedia
    }

    @discardableResult
    func createPlaylist(named name: String, description: String? = nil) throws -> Playlist {
        var snapshot = try loadSnapshot()
        let trimmedName = normalizedName(name)

        guard !trimmedName.isEmpty else {
            throw MediaLibraryError.emptyName("Playlist")
        }

        guard !snapshot.playlists.contains(where: { isSameName($0.name, trimmedName) }) else {
            throw MediaLibraryError.duplicateName(trimmedName)
        }

        let playlist = Playlist(name: trimmedName, description: normalizedOptionalText(description))
        snapshot.playlists.insert(playlist, at: 0)
        try saveSnapshot(snapshot)
        return playlist
    }

    @discardableResult
    func renamePlaylist(_ playlistID: Playlist.ID, name: String, description: String? = nil) throws -> Playlist {
        var snapshot = try loadSnapshot()
        let trimmedName = normalizedName(name)

        guard !trimmedName.isEmpty else {
            throw MediaLibraryError.emptyName("Playlist")
        }

        guard let playlistIndex = snapshot.playlists.firstIndex(where: { $0.id == playlistID }) else {
            throw MediaLibraryError.missingPlaylist
        }

        guard !snapshot.playlists.contains(where: { $0.id != playlistID && isSameName($0.name, trimmedName) }) else {
            throw MediaLibraryError.duplicateName(trimmedName)
        }

        snapshot.playlists[playlistIndex].name = trimmedName
        snapshot.playlists[playlistIndex].description = normalizedOptionalText(description)
        snapshot.playlists[playlistIndex].updatedAt = Date()

        let updatedPlaylist = snapshot.playlists[playlistIndex]
        try saveSnapshot(snapshot)
        return updatedPlaylist
    }

    func deletePlaylist(_ playlistID: Playlist.ID) throws {
        var snapshot = try loadSnapshot()
        snapshot.playlists.removeAll { $0.id == playlistID }
        try saveSnapshot(snapshot)
    }

    @discardableResult
    func addMedia(_ mediaID: MediaFile.ID, to playlistID: Playlist.ID) throws -> Playlist {
        var snapshot = try loadSnapshot()

        guard snapshot.mediaFiles.contains(where: { $0.id == mediaID }) else {
            throw MediaLibraryError.missingMedia
        }

        guard let playlistIndex = snapshot.playlists.firstIndex(where: { $0.id == playlistID }) else {
            throw MediaLibraryError.missingPlaylist
        }

        if !snapshot.playlists[playlistIndex].mediaIDs.contains(mediaID) {
            snapshot.playlists[playlistIndex].mediaIDs.append(mediaID)
            snapshot.playlists[playlistIndex].updatedAt = Date()
        }

        let updatedPlaylist = snapshot.playlists[playlistIndex]
        try saveSnapshot(snapshot)
        return updatedPlaylist
    }

    @discardableResult
    func removeMedia(_ mediaID: MediaFile.ID, from playlistID: Playlist.ID) throws -> Playlist {
        var snapshot = try loadSnapshot()

        guard let playlistIndex = snapshot.playlists.firstIndex(where: { $0.id == playlistID }) else {
            throw MediaLibraryError.missingPlaylist
        }

        snapshot.playlists[playlistIndex].mediaIDs.removeAll { $0 == mediaID }
        snapshot.playlists[playlistIndex].updatedAt = Date()

        let updatedPlaylist = snapshot.playlists[playlistIndex]
        try saveSnapshot(snapshot)
        return updatedPlaylist
    }

    @discardableResult
    func createTag(named name: String, colorHex: String = "#22B8A7") throws -> Tag {
        var snapshot = try loadSnapshot()
        let trimmedName = normalizedName(name)

        guard !trimmedName.isEmpty else {
            throw MediaLibraryError.emptyName("Tag")
        }

        guard !snapshot.tags.contains(where: { isSameName($0.name, trimmedName) }) else {
            throw MediaLibraryError.duplicateName(trimmedName)
        }

        let tag = Tag(name: trimmedName, colorHex: colorHex)
        snapshot.tags.insert(tag, at: 0)
        try saveSnapshot(snapshot)
        return tag
    }

    @discardableResult
    func saveURLBookmark(_ bookmark: URLBookmark) throws -> URLBookmark {
        // COMPLIANCE: URL bookmarks only. Remote media is never handled in BMO Vault.
        var snapshot = try loadSnapshot()
        let normalizedURL = normalizedBookmarkURL(bookmark.url)

        if let bookmarkIndex = snapshot.urlBookmarks.firstIndex(where: { normalizedBookmarkURL($0.url) == normalizedURL }) {
            snapshot.urlBookmarks[bookmarkIndex].title = normalizedName(bookmark.title)
            snapshot.urlBookmarks[bookmarkIndex].notes = bookmark.notes
            snapshot.urlBookmarks[bookmarkIndex].thumbnailData = bookmark.thumbnailData ?? snapshot.urlBookmarks[bookmarkIndex].thumbnailData
            snapshot.urlBookmarks[bookmarkIndex].tags = bookmark.tags

            let updatedBookmark = snapshot.urlBookmarks[bookmarkIndex]
            try saveSnapshot(snapshot)
            return updatedBookmark
        }

        snapshot.urlBookmarks.insert(bookmark, at: 0)
        try saveSnapshot(snapshot)
        return bookmark
    }

    @discardableResult
    func recordURLBookmarkOpened(_ bookmarkID: URLBookmark.ID) throws -> URLBookmark {
        // COMPLIANCE: URL bookmarks only. Opening is handled by Safari or
        // the official app; BMO Vault never plays remote media inline.
        let snapshot = try loadSnapshot()

        guard let bookmarkIndex = snapshot.urlBookmarks.firstIndex(where: { $0.id == bookmarkID }) else {
            throw MediaLibraryError.missingBookmark
        }

        let updatedBookmark = snapshot.urlBookmarks[bookmarkIndex]
        try saveSnapshot(snapshot)
        return updatedBookmark
    }

    func deleteTag(_ tagID: Tag.ID) throws {
        var snapshot = try loadSnapshot()

        guard snapshot.tags.contains(where: { $0.id == tagID }) else {
            throw MediaLibraryError.missingTag
        }

        let deletedTagNames = snapshot.tags
            .filter { $0.id == tagID }
            .map(\.name)

        snapshot.tags.removeAll { $0.id == tagID }

        for index in snapshot.mediaFiles.indices {
            snapshot.mediaFiles[index].tagIDs.removeAll { $0 == tagID }
        }

        for index in snapshot.urlBookmarks.indices {
            snapshot.urlBookmarks[index].tags.removeAll { tagValue in
                tagValue == tagID.uuidString || deletedTagNames.contains(tagValue)
            }
        }

        try saveSnapshot(snapshot)
    }

    private func importSingleMediaFile(
        from sourceURL: URL,
        into snapshot: inout LibrarySnapshot
    ) async throws -> SingleImportResult {
        let originalFilename = sourceURL.lastPathComponent

        guard fileManager.fileExists(atPath: sourceURL.path) else {
            throw MediaLibraryError.missingSourceFile(originalFilename)
        }

        let fileExtension = sourceURL.bmoNormalizedFileExtension

        guard supportedFileExtensions.contains(fileExtension) else {
            throw MediaLibraryError.unsupportedFileType(fileExtension.isEmpty ? "file" : fileExtension)
        }

        let fileSize = try fileManager.bmoFileSize(at: sourceURL)
        let fileHash = try sha256(for: sourceURL)

        if let duplicate = duplicateMedia(
            in: snapshot,
            originalFilename: originalFilename,
            fileSize: fileSize,
            sha256: fileHash
        ) {
            return .duplicate(duplicate)
        }

        let storedFilename = uniqueStoredFilename(
            preferredFilename: makeStoredFilename(originalFilename: originalFilename, sha256: fileHash)
        )
        let destinationURL = preferredStorageDirectory.appendingPathComponent(storedFilename)

        try fileManager.copyItem(at: sourceURL, to: destinationURL)

        guard fileManager.fileExists(atPath: destinationURL.path),
              (try? fileManager.bmoFileSize(at: destinationURL)) == fileSize else {
            try? fileManager.removeItem(at: destinationURL)
            throw MediaLibraryError.copyFailed(originalFilename)
        }

        let metadata = (try? await metadataService.loadMetadata(from: destinationURL)) ?? .empty
        let fallbackTitle = sourceURL.bmoDisplayName
        let typeIdentifier = UTType(filenameExtension: fileExtension)?.identifier ?? "public.data"

        let mediaFile = MediaFile(
            originalFilename: originalFilename,
            storedFilename: storedFilename,
            fileExtension: fileExtension,
            contentTypeIdentifier: typeIdentifier,
            sha256: fileHash,
            kind: mediaKind(for: fileExtension),
            title: metadata.title ?? fallbackTitle,
            artist: metadata.artist,
            albumTitle: metadata.albumTitle,
            artworkData: metadata.artworkData,
            duration: metadata.duration,
            fileSize: fileSize,
            importedAt: Date()
        )

        snapshot.mediaFiles.insert(mediaFile, at: 0)
        return .imported(mediaFile)
    }

    private func ensureStorageExists() throws {
        do {
            try fileManager.bmoEnsureDirectoryExists(at: preferredStorageDirectory)
            try fileManager.bmoEnsureParentDirectoryExists(for: metadataStoreURL)
        } catch {
            throw MediaLibraryError.cannotCreateStorage(metadataStoreURL.deletingLastPathComponent())
        }
    }

    private func duplicateMedia(
        in snapshot: LibrarySnapshot,
        originalFilename: String,
        fileSize: Int64,
        sha256: String
    ) -> MediaFile? {
        if let exactMatch = snapshot.mediaFiles.first(where: { $0.sha256 == sha256 }) {
            return exactMatch
        }

        return snapshot.mediaFiles.first { mediaFile in
            mediaFile.fileSize == fileSize
            && mediaFile.originalFilename.compare(originalFilename, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
    }

    private func makeStoredFilename(originalFilename: String, sha256: String) -> String {
        let originalURL = URL(fileURLWithPath: originalFilename)
        let baseName = originalURL.deletingPathExtension().lastPathComponent
        let sanitizedBaseName = sanitizedFilenameComponent(baseName)
        let fileExtension = originalURL.pathExtension.lowercased()
        let hashPrefix = String(sha256.prefix(12))

        if fileExtension.isEmpty {
            return "\(hashPrefix)-\(sanitizedBaseName)"
        }

        return "\(hashPrefix)-\(sanitizedBaseName).\(fileExtension)"
    }

    private func uniqueStoredFilename(preferredFilename: String) -> String {
        let preferredURL = preferredStorageDirectory.appendingPathComponent(preferredFilename)

        guard fileManager.fileExists(atPath: preferredURL.path) else {
            return preferredFilename
        }

        let filenameURL = URL(fileURLWithPath: preferredFilename)
        let baseName = filenameURL.deletingPathExtension().lastPathComponent
        let fileExtension = filenameURL.pathExtension

        for index in 2...999 {
            let candidate: String

            if fileExtension.isEmpty {
                candidate = "\(baseName)-\(index)"
            } else {
                candidate = "\(baseName)-\(index).\(fileExtension)"
            }

            let candidateURL = preferredStorageDirectory.appendingPathComponent(candidate)

            if !fileManager.fileExists(atPath: candidateURL.path) {
                return candidate
            }
        }

        return "\(UUID().uuidString)-\(preferredFilename)"
    }

    private func sanitizedFilenameComponent(_ value: String) -> String {
        let allowedCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
        let scalars = value.unicodeScalars.map { scalar in
            allowedCharacters.contains(scalar) ? Character(scalar) : "-"
        }
        let result = String(scalars).trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? "media" : result
    }

    private func mediaKind(for fileExtension: String) -> MediaFile.MediaKind {
        switch fileExtension.lowercased() {
        case "mp4", "mov":
            return .video
        default:
            return .audio
        }
    }

    private func sha256(for url: URL) throws -> String {
        guard let fileHandle = try? FileHandle(forReadingFrom: url) else {
            throw MediaLibraryError.cannotHashFile(url.lastPathComponent)
        }

        defer {
            try? fileHandle.close()
        }

        var hasher = SHA256()

        do {
            while true {
                let data = try fileHandle.read(upToCount: 1024 * 1024)

                guard let data, !data.isEmpty else {
                    break
                }

                hasher.update(data: data)
            }
        } catch {
            throw MediaLibraryError.cannotHashFile(url.lastPathComponent)
        }

        return hasher.finalize().map {
            String(format: "%02x", $0)
        }.joined()
    }

    private func updateMedia(
        id mediaID: MediaFile.ID,
        mutation: (inout MediaFile) -> Void
    ) throws -> MediaFile {
        var snapshot = try loadSnapshot()

        guard let mediaIndex = snapshot.mediaFiles.firstIndex(where: { $0.id == mediaID }) else {
            throw MediaLibraryError.missingMedia
        }

        mutation(&snapshot.mediaFiles[mediaIndex])

        let updatedMedia = snapshot.mediaFiles[mediaIndex]
        try saveSnapshot(snapshot)
        return updatedMedia
    }

    private func normalizedName(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func normalizedOptionalText(_ value: String?) -> String? {
        let trimmedValue = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedValue?.isEmpty == false ? trimmedValue : nil
    }

    private func isSameName(_ lhs: String, _ rhs: String) -> Bool {
        lhs.compare(rhs, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }

    private func normalizedBookmarkURL(_ urlString: String) -> String {
        // COMPLIANCE: URL bookmarks only. This normalizes bookmark identity.
        var components = URLComponents(string: urlString)

        let normalizedScheme = components?.scheme?.lowercased()
        let normalizedHost = components?.host?.lowercased()
        components?.scheme = normalizedScheme
        components?.host = normalizedHost

        let value = components?.url?.absoluteString ?? urlString
        return value.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    private enum SingleImportResult {
        case imported(MediaFile)
        case duplicate(MediaFile)
    }

    private func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
