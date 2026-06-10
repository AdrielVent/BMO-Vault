import Foundation

struct Cartridge: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var name: String
    var description: String?
    var systemIcon: String
    var mediaIDs: [MediaFile.ID]
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        description: String? = nil,
        systemIcon: String = "gamecontroller.fill",
        mediaIDs: [MediaFile.ID] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.systemIcon = systemIcon
        self.mediaIDs = mediaIDs
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
