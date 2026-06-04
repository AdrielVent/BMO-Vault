import Foundation

struct MediaImportReport: Equatable, Sendable {
    var imported: [MediaFile] = []
    var duplicates: [MediaFile] = []
    var failures: [MediaImportFailure] = []

    var importedCount: Int {
        imported.count
    }

    var duplicateCount: Int {
        duplicates.count
    }

    var failureCount: Int {
        failures.count
    }

    var isEmpty: Bool {
        imported.isEmpty && duplicates.isEmpty && failures.isEmpty
    }

    var summary: String {
        if isEmpty {
            return "Nothing selected"
        }

        var parts: [String] = []

        if importedCount > 0 {
            parts.append("\(importedCount) imported")
        }

        if duplicateCount > 0 {
            parts.append("\(duplicateCount) duplicate\(duplicateCount == 1 ? "" : "s")")
        }

        if failureCount > 0 {
            parts.append("\(failureCount) failed")
        }

        return parts.joined(separator: ", ")
    }
}

struct MediaImportFailure: Identifiable, Equatable, Sendable {
    let id = UUID()
    var sourceName: String
    var reason: String
}
