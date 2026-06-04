// ─────────────────────────────────────────
// FILE: BMO Vault/ViewModels/ShareExtensionViewModel.swift
// TARGET: Share Extension
// ─────────────────────────────────────────

import Foundation
import UniformTypeIdentifiers
import UIKit

@MainActor
final class ShareExtensionViewModel: ObservableObject {
    enum ShareState: Equatable {
        case idle
        case validating
        case ready
        case importing
        case saved(String)
        case unsupported(String)
        case failed(String)

        var title: String {
            switch self {
            case .idle:
                return "Ready to Import"
            case .validating:
                return "Checking item..."
            case .ready:
                return "Ready to Import"
            case .importing:
                return "Importing..."
            case .saved:
                return "Saved"
            case .unsupported:
                return "Unsupported"
            case .failed:
                return "Could Not Save"
            }
        }

        var detail: String {
            switch self {
            case .idle:
                return "Waiting for shared items."
            case .validating:
                return "Reading the Share Sheet payload."
            case .ready:
                return "BMO Vault can save these items."
            case .importing:
                return "Saving into the shared vault."
            case .saved(let summary):
                return summary
            case .unsupported(let reason), .failed(let reason):
                return reason
            }
        }
    }

    struct PreviewItem: Identifiable, Equatable {
        enum Kind: Equatable {
            case localMedia
            case webBookmark
            case unsupported

            var title: String {
                switch self {
                case .localMedia:
                    return "Local Media File"
                case .webBookmark:
                    return "Web Bookmark"
                case .unsupported:
                    return "Unsupported"
                }
            }

            var systemImage: String {
                switch self {
                case .localMedia:
                    return "tray.and.arrow.down.fill"
                case .webBookmark:
                    return "safari.fill"
                case .unsupported:
                    return "exclamationmark.triangle.fill"
                }
            }
        }

        let id = UUID()
        var kind: Kind
        var title: String
        var subtitle: String
    }

    @Published private(set) var state: ShareState = .idle
    @Published private(set) var previewItems: [PreviewItem] = []
    @Published var notes = ""

    private weak var extensionContext: NSExtensionContext?
    private var pendingItems: [PendingShareItem] = []
    private var temporaryFileURLs: [URL] = []
    private var activeSecurityScopedURLs: [URL] = []
    private let importManager: ShareImportManager

    init(
        extensionContext: NSExtensionContext? = nil,
        importManager: ShareImportManager = .shared
    ) {
        self.extensionContext = extensionContext
        self.importManager = importManager
    }

    var containsWebBookmark: Bool {
        pendingItems.contains { item in
            if case .webBookmark = item {
                return true
            }
            return false
        }
    }

    var containsLocalMedia: Bool {
        pendingItems.contains { item in
            if case .localMedia = item {
                return true
            }
            return false
        }
    }

    var canSave: Bool {
        state == .ready && !pendingItems.isEmpty
    }

    var canOpenApp: Bool {
        if case .saved = state {
            return true
        }
        return false
    }

    func setExtensionContext(_ extensionContext: NSExtensionContext?) {
        self.extensionContext = extensionContext
    }

    func loadSharedItemsIfNeeded() async {
        guard pendingItems.isEmpty, previewItems.isEmpty else { return }
        await loadSharedItems()
    }

    func loadSharedItems() async {
        state = .validating
        pendingItems = []
        previewItems = []
        cleanupTemporaryFiles()

        guard let attachments = extensionContext?.inputItems
            .compactMap({ $0 as? NSExtensionItem })
            .compactMap(\.attachments)
            .flatMap({ $0 }),
            !attachments.isEmpty else {
            state = .unsupported("No shareable items were found.")
            return
        }

        for provider in attachments {
            await inspect(provider)
        }

        if pendingItems.isEmpty {
            if previewItems.isEmpty {
                state = .unsupported("BMO Vault accepts MP3, M4A, AAC, WAV, MP4, MOV, and web links.")
            } else {
                state = .unsupported("This item is not a supported local media file or web bookmark.")
            }
        } else {
            state = .ready
        }
    }

    func save() async {
        guard !pendingItems.isEmpty else {
            state = .unsupported("Nothing supported is ready to save.")
            return
        }

        state = .importing

        let localMediaURLs = pendingItems.compactMap { item -> URL? in
            if case .localMedia(let url) = item {
                return url
            }
            return nil
        }

        let webBookmarks = pendingItems.compactMap { item -> WebBookmarkDraft? in
            if case .webBookmark(let draft) = item {
                return draft
            }
            return nil
        }

        var savedParts: [String] = []
        var failures: [String] = []

        for localMediaURL in localMediaURLs {
            do {
                let outcome = try await importManager.importLocalMedia(from: localMediaURL)
                savedParts.append(outcome.message)
            } catch {
                failures.append("\(localMediaURL.lastPathComponent): \(error.localizedDescription)")
            }
        }

        for draft in webBookmarks {
            do {
                // COMPLIANCE: URL bookmarks only. Remote media is never handled in BMO Vault.
                let outcome = try await importManager.saveWebBookmark(
                    url: draft.url,
                    fallbackTitle: draft.title,
                    notes: notes
                )
                savedParts.append(outcome.message)
            } catch {
                failures.append("\(draft.displayTitle): \(error.localizedDescription)")
            }
        }

        cleanupTemporaryFiles()

        if failures.isEmpty {
            state = .saved(savedParts.isEmpty ? "Saved to BMO Vault." : savedParts.joined(separator: ", "))
        } else if savedParts.isEmpty {
            state = .failed(failures.joined(separator: "\n"))
        } else {
            state = .saved("\(savedParts.joined(separator: ", ")). Some items failed: \(failures.joined(separator: "; "))")
        }
    }

    func openBMO() {
        // COMPLIANCE: URL bookmarks only. This URL opens the main app.
        guard let url = URL(string: "bmovault://library") else { return }
        extensionContext?.open(url, completionHandler: nil)
    }

    private func inspect(_ provider: NSItemProvider) async {
        // COMPLIANCE: URL bookmarks only. Shared web URLs become bookmark metadata.
        if let fileURL = try? await provider.bmoLoadURL(for: .fileURL) {
            addURL(fileURL, suggestedTitle: provider.suggestedName)
            return
        }

        if let mediaTypeIdentifier = provider.bmoSupportedMediaTypeIdentifier,
           let stagedFileURL = try? await provider.bmoCopyFileRepresentation(forTypeIdentifier: mediaTypeIdentifier) {
            temporaryFileURLs.append(stagedFileURL)
            addURL(stagedFileURL, suggestedTitle: provider.suggestedName)
            return
        }

        if let url = try? await provider.bmoLoadURL(for: .url) {
            addURL(url, suggestedTitle: provider.suggestedName)
            return
        }

        if let text = try? await provider.bmoLoadString(for: .plainText),
           let url = text.bmoFirstWebURL {
            addURL(url, suggestedTitle: provider.suggestedName)
            return
        }

        previewItems.append(
            PreviewItem(
                kind: .unsupported,
                title: provider.suggestedName ?? "Shared Item",
                subtitle: "Unsupported item type"
            )
        )
    }

    private func addURL(_ url: URL, suggestedTitle: String?) {
        // COMPLIANCE: URL bookmarks only. HTTP/HTTPS shares become Open Online
        // bookmarks; only local file URLs can become offline media.
        if url.isFileURL {
            guard isSupportedMediaFile(url) else {
                previewItems.append(
                    PreviewItem(
                        kind: .unsupported,
                        title: url.lastPathComponent,
                        subtitle: "Unsupported file type"
                    )
                )
                return
            }

            if url.startAccessingSecurityScopedResource() {
                activeSecurityScopedURLs.append(url)
            }

            pendingItems.append(.localMedia(url))
            previewItems.append(
                PreviewItem(
                    kind: .localMedia,
                    title: url.lastPathComponent,
                    subtitle: "Offline import"
                )
            )
            return
        }

        guard url.bmoIsWebURL else {
            previewItems.append(
                PreviewItem(
                    kind: .unsupported,
                    title: suggestedTitle ?? url.absoluteString,
                    subtitle: "Only HTTP and HTTPS bookmarks are supported"
                )
            )
            return
        }

        let draft = WebBookmarkDraft(
            url: url,
            title: suggestedTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        pendingItems.append(.webBookmark(draft))
        previewItems.append(
            PreviewItem(
                kind: .webBookmark,
                title: draft.displayTitle,
                subtitle: "Open Online"
            )
        )
    }

    private func isSupportedMediaFile(_ url: URL) -> Bool {
        importManager.isSupportedLocalMedia(url)
    }

    private func cleanupTemporaryFiles() {
        for fileURL in temporaryFileURLs {
            try? FileManager.default.removeItem(at: fileURL)
        }
        temporaryFileURLs = []

        for url in activeSecurityScopedURLs {
            url.stopAccessingSecurityScopedResource()
        }
        activeSecurityScopedURLs = []
    }
}

private enum PendingShareItem {
    case localMedia(URL)
    case webBookmark(WebBookmarkDraft)
}

private struct WebBookmarkDraft {
    var url: URL
    var title: String?

    var displayTitle: String {
        if let title, !title.isEmpty {
            return title
        }

        return url.host(percentEncoded: false) ?? url.absoluteString
    }
}

private enum ShareItemProviderError: LocalizedError {
    case missingURL
    case missingFileRepresentation

    var errorDescription: String? {
        switch self {
        case .missingURL:
            return "The shared URL could not be read."
        case .missingFileRepresentation:
            return "The shared file could not be staged for import."
        }
    }
}

private extension NSItemProvider {
    @MainActor
    var bmoSupportedMediaTypeIdentifier: String? {
        registeredTypeIdentifiers.first { identifier in
            guard let type = UTType(identifier) else { return false }

            return type.conforms(to: .audio)
                || type.conforms(to: .movie)
                || UTType.bmoSupportedMediaTypes.contains { supportedType in
                    type.conforms(to: supportedType) || supportedType.conforms(to: type)
                }
        }
    }

    @MainActor
    func bmoLoadURL(for type: UTType) async throws -> URL {
        // COMPLIANCE: URL bookmarks only. This reads the shared URL value from the Share Sheet.
        try await withCheckedThrowingContinuation { continuation in
            loadItem(forTypeIdentifier: type.identifier, options: nil) { item, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                if let url = item as? URL {
                    continuation.resume(returning: url)
                    return
                }

                if let url = item as? NSURL {
                    continuation.resume(returning: url as URL)
                    return
                }

                if let data = item as? Data,
                   let url = URL(dataRepresentation: data, relativeTo: nil) {
                    continuation.resume(returning: url)
                    return
                }

                continuation.resume(throwing: ShareItemProviderError.missingURL)
            }
        }
    }

    @MainActor
    func bmoCopyFileRepresentation(forTypeIdentifier typeIdentifier: String) async throws -> URL {
        // COMPLIANCE: Local file handoff only. This stages an already-shared
        // local file for import and never reads media from a web URL.
        try await withCheckedThrowingContinuation { continuation in
            loadFileRepresentation(forTypeIdentifier: typeIdentifier) { fileURL, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                guard let fileURL else {
                    continuation.resume(throwing: ShareItemProviderError.missingFileRepresentation)
                    return
                }

                let stagedURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent(UUID().uuidString)
                    .appendingPathExtension(fileURL.pathExtension)

                do {
                    try FileManager.default.copyItem(at: fileURL, to: stagedURL)
                    continuation.resume(returning: stagedURL)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    @MainActor
    func bmoLoadString(for type: UTType) async throws -> String {
        // COMPLIANCE: URL bookmarks only. Plain text is scanned for an http/https bookmark URL.
        try await withCheckedThrowingContinuation { continuation in
            loadItem(forTypeIdentifier: type.identifier, options: nil) { item, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                if let text = item as? String {
                    continuation.resume(returning: text)
                    return
                }

                if let data = item as? Data,
                   let text = String(data: data, encoding: .utf8) {
                    continuation.resume(returning: text)
                    return
                }

                continuation.resume(throwing: ShareItemProviderError.missingURL)
            }
        }
    }
}

private extension String {
    var bmoFirstWebURL: URL? {
        // COMPLIANCE: URL bookmarks only. This finds an http/https URL string for bookmark saving.
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let range = NSRange(startIndex..<endIndex, in: self)

        return detector?
            .firstMatch(in: self, range: range)?
            .url
            .flatMap { $0.bmoIsWebURL ? $0 : nil }
    }
}
