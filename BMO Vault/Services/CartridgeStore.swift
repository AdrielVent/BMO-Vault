import Foundation
import Observation

@Observable
@MainActor
final class CartridgeStore {
    var cartridges: [Cartridge] = []
    
    @ObservationIgnored
    private let storageKey = "bmo_cartridges_store"
    
    init() {
        load()
        if cartridges.isEmpty {
            seedDefaultCartridges()
        }
    }
    
    func save() {
        do {
            let data = try JSONEncoder().encode(cartridges)
            UserDefaults.standard.set(data, forKey: storageKey)
        } catch {
            print("Failed to save cartridges: \(error)")
        }
    }
    
    func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else { return }
        do {
            cartridges = try JSONDecoder().decode([Cartridge].self, from: data)
        } catch {
            print("Failed to load cartridges: \(error)")
        }
    }
    
    func addMedia(_ mediaID: UUID, to cartridgeID: UUID) {
        if let index = cartridges.firstIndex(where: { $0.id == cartridgeID }) {
            if !cartridges[index].mediaIDs.contains(mediaID) {
                cartridges[index].mediaIDs.append(mediaID)
                cartridges[index].updatedAt = Date()
                save()
            }
        }
    }
    
    func removeMedia(_ mediaID: UUID, from cartridgeID: UUID) {
        if let index = cartridges.firstIndex(where: { $0.id == cartridgeID }) {
            cartridges[index].mediaIDs.removeAll { $0 == mediaID }
            cartridges[index].updatedAt = Date()
            save()
        }
    }
    
    func removeMediaFromAllCartridges(_ mediaID: UUID) {
        var changed = false
        for index in cartridges.indices {
            if cartridges[index].mediaIDs.contains(mediaID) {
                cartridges[index].mediaIDs.removeAll { $0 == mediaID }
                cartridges[index].updatedAt = Date()
                changed = true
            }
        }
        if changed {
            save()
        }
    }
    
    func getRoadTripCartridge() -> Cartridge? {
        return cartridges.first(where: { $0.name == "Road Trip" })
    }
    
    private func seedDefaultCartridges() {
        cartridges = [
            Cartridge(name: "Road Trip", systemIcon: "car.fill"),
            Cartridge(name: "Gym", systemIcon: "dumbbell.fill"),
            Cartridge(name: "Study", systemIcon: "book.fill"),
            Cartridge(name: "Sleep", systemIcon: "moon.fill"),
            Cartridge(name: "Favorites", systemIcon: "heart.fill"),
            Cartridge(name: "ASMR", systemIcon: "ear.fill"),
            Cartridge(name: "Music", systemIcon: "music.note"),
            Cartridge(name: "Videos", systemIcon: "play.tv.fill")
        ]
        save()
    }
}
