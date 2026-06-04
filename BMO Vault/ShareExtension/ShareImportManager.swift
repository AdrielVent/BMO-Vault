// ─────────────────────────────────────────
// FILE: BMO Vault/ShareExtension/ShareImportManager.swift
// TARGET: Share Extension
// ─────────────────────────────────────────

import AVFoundation
import CryptoKit
import Foundation
import UniformTypeIdentifiers

struct ShareImportOutcome: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case localMedia
        case webBookmark
        case duplicate
    }

    var kind: Kind
    var message: String
}

enum ShareImportManagerError: LocalizedError, Sendable {
    case unsupportedFileType(String)
    case missingAppGroupContainer
    case noImportResult
    case invalidWebURL

    var errorDescription: String? {
        switch self {
        case .unsupportedFileType(let value):
            return "\(value) is not a supported BMO Vault media file."
        case .missingAppGroupContainer:
            return "BMO Vault could not access the shared App Group container."
        case .noImportResult:
            return "The shared item could not be imported."
        case .invalidWebURL:
            return "Only HTTP and HTTPS links can be saved as bookmarks."
        }
    }
}

final class ShareImportManager: Sendable {
    static let shared = ShareImportManager()

    private let appGroupIdentifier = FileManager.bmoAppGroupIdentifier
    private let mediaLibrary: MediaLibrary
    private let urlBookmarkService: URLBookmarkService

    init(
        mediaLibrary: MediaLibrary = .shared,
        urlBookmarkService: URLBookmarkService = .shared
    ) {
        self.mediaLibrary = mediaLibrary
        self.urlBookmarkService = urlBookmarkService
    }

    func importLocalMedia(from fileURL: URL) async throws -> ShareImportOutcome {
        try validateSupportedLocalMedia(fileURL)
        _ = try appGroupContainerURL()

        let scopedAccessStarted = fileURL.startAccessingSecurityScopedResource()
        defer {
            if scopedAccessStarted {
                fileURL.stopAccessingSecurityScopedResource()
            }
        }

        let lightweightHash = try? first64KBHash(for: fileURL)
        let report = await mediaLibrary.importMedia(from: [fileURL])

        if let failure = report.failures.first {
            throw MediaLibraryError.unsupportedFileType("\(failure.sourceName): \(failure.reason)")
        }

        if let imported = report.imported.first {
            let hashMessage = lightweightHash == nil ? "" : " Verified with lightweight hash."
            return ShareImportOutcome(
                kind: .localMedia,
                message: "\(imported.displayTitle) imported for offline playback.\(hashMessage)"
            )
        }

        if let duplicate = report.duplicates.first {
            return ShareImportOutcome(
                kind: .duplicate,
                message: "\(duplicate.displayTitle) is already in the vault."
            )
        }

        throw ShareImportManagerError.noImportResult
    }

    func saveWebBookmark(url: URL, fallbackTitle: String?, notes: String) async throws -> ShareImportOutcome {
        // COMPLIANCE: URL bookmarks only. Remote media is never handled in BMO Vault.
        guard url.bmoIsWebURL else {
            throw ShareImportManagerError.invalidWebURL
        }

        let title = fallbackTitle?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            ?? url.host(percentEncoded: false)
            ?? "Web Bookmark"

        _ = try await urlBookmarkService.saveBookmark(
            url: url,
            title: title,
            notes: notes,
            thumbnailData: nil
        )

        return ShareImportOutcome(
            kind: .webBookmark,
            message: "\(title) saved as Open Online bookmark."
        )
    }

    func isSupportedLocalMedia(_ fileURL: URL) -> Bool {
        guard fileURL.isFileURL else { return false }
        return (try? validateSupportedLocalMedia(fileURL)) != nil
    }

    private func validateSupportedLocalMedia(_ fileURL: URL) throws {
        let fileExtension = fileURL.pathExtension.lowercased()

        guard let fileType = UTType(filenameExtension: fileExtension) else {
            throw ShareImportManagerError.unsupportedFileType(fileExtension.isEmpty ? "file" : fileExtension)
        }

        let acceptedTypes: [UTType] = [
            UTType(filenameExtension: "mp3"),
            UTType(filenameExtension: "m4a"),
            UTType(filenameExtension: "aac"),
            UTType(filenameExtension: "wav"),
            UTType(filenameExtension: "mp4"),
            UTType(filenameExtension: "mov"),
            UTType("public.mp3"),
            UTType("public.mpeg-4-audio"),
            UTType("public.aac-audio"),
            UTType("com.apple.m4a-audio"),
            UTType("public.wav-audio"),
            UTType("public.mpeg-4"),
            UTType("com.apple.quicktime-movie"),
            .audio,
            .movie
        ].compactMap { $0 }

        let isAccepted = acceptedTypes.contains { acceptedType in
            fileType.conforms(to: acceptedType) || acceptedType.conforms(to: fileType)
        }

        guard isAccepted else {
            throw ShareImportManagerError.unsupportedFileType(fileExtension.isEmpty ? fileType.identifier : fileExtension)
        }
    }

    private func appGroupContainerURL() throws -> URL {
        guard let containerURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroupIdentifier
        ) else {
            throw ShareImportManagerError.missingAppGroupContainer
        }

        return containerURL
    }

    private func first64KBHash(for fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        let data = try handle.read(upToCount: 64 * 1024) ?? Data()
        let digest = SHA256.hash(data: data)

        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
