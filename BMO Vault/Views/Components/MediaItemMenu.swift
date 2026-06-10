import SwiftUI

struct MediaItemMenu: View {
    let media: MediaFile
    @EnvironmentObject private var libraryViewModel: LibraryViewModel
    @Environment(PlayerViewModel.self) private var playerViewModel
    @EnvironmentObject private var cartridgeStore: CartridgeStore
    
    @State private var showingDeleteConfirmation = false
    
    var body: some View {
        Group {
            Button {
                playerViewModel.play(media: media, in: [media])
            } label: {
                Label("Play", systemImage: "play.fill")
            }
            
            Button {
                Task {
                    await libraryViewModel.toggleFavorite(media)
                }
            } label: {
                Label(media.isFavorite ? "Unfavorite" : "Favorite", systemImage: media.isFavorite ? "heart.slash.fill" : "heart.fill")
            }
            
            if media.isVideo {
                Button {
                    Task {
                        await libraryViewModel.removeFromMemory(media.id)
                    }
                } label: {
                    Label("Remove from Memory", systemImage: "eye.slash.fill")
                }
            }
            
            Divider()
            
            Menu {
                ForEach(cartridgeStore.cartridges) { cartridge in
                    let inCartridge = cartridge.mediaIDs.contains(media.id)
                    Button {
                        if inCartridge {
                            cartridgeStore.removeMedia(media.id, from: cartridge.id)
                        } else {
                            cartridgeStore.addMedia(media.id, to: cartridge.id)
                        }
                    } label: {
                        Label(cartridge.name, systemImage: inCartridge ? "checkmark.circle.fill" : "circle")
                    }
                }
            } label: {
                Label("Add to Cartridge...", systemImage: "square.grid.2x2.fill")
            }
            
            Divider()
            
            Button(role: .destructive) {
                // To show a confirmation dialog, we actually need the state to be in the parent,
                // but for context menus, a standard destructive button will just act immediately
                // or we can use a confirmationDialog in the parent. Let's just delete it directly 
                // since standard iOS context menus handle destructive roles with red text.
                deleteMedia()
            } label: {
                Label("Delete Local File", systemImage: "trash.fill")
            }
        }
    }
    
    private func deleteMedia() {
        Task {
            cartridgeStore.removeMediaFromAllCartridges(media.id)
            ArtworkCache.shared.clearThumbnailCache(for: media.id.uuidString)
            playerViewModel.stopPlaybackIfCurrentMediaDeleted(media.id)
            await libraryViewModel.deleteLocalMedia(media.id)
        }
    }
}
