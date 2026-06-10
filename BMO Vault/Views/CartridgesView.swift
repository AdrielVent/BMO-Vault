import SwiftUI

struct CartridgesView: View {
    @EnvironmentObject private var cartridgeStore: CartridgeStore
    @Environment(PlayerViewModel.self) private var playerViewModel
    @EnvironmentObject private var libraryViewModel: LibraryViewModel
    
    @State private var showingNewCartridgeSheet = false
    @State private var newCartridgeName = ""

    let columns = [GridItem(.adaptive(minimum: 150), spacing: 16)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: BMOTheme.spaceLg) {
                    
                    // Road Trip Ready Banner
                    if let roadTrip = cartridgeStore.getRoadTripCartridge() {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Road Trip Ready")
                                        .font(.title3.weight(.bold))
                                        .foregroundColor(BMOTheme.surfaceTeal)
                                    Text("\(roadTrip.mediaIDs.count) items offline")
                                        .font(.caption)
                                        .foregroundColor(BMOTheme.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "car.fill")
                                    .font(.title)
                                    .foregroundColor(BMOTheme.surfaceTeal)
                            }
                            
                            Button {
                                playCartridge(roadTrip)
                            } label: {
                                HStack {
                                    Image(systemName: "play.fill")
                                    Text("Play Road Trip Pack")
                                        .font(.headline)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(BMOTheme.accentYellow)
                                .foregroundColor(.black)
                                .cornerRadius(8)
                            }
                        }
                        .padding(16)
                        .background(Color.bmoScreenInk.opacity(0.1))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(BMOTheme.surfaceTeal.opacity(0.3), lineWidth: 1)
                        )
                        .cornerRadius(16)
                        .padding(.horizontal, BMOTheme.spaceLg)
                    }

                    // User Cartridges
                    HStack {
                        Text("My Cartridges")
                            .font(.title2.weight(.black))
                            .foregroundStyle(BMOTheme.textPrimary)
                        
                        Spacer()
                        
                        Button {
                            showingNewCartridgeSheet = true
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundStyle(BMOTheme.accentYellow)
                        }
                    }
                    .padding(.horizontal, BMOTheme.spaceLg)

                    if cartridgeStore.cartridges.isEmpty {
                        VStack(spacing: BMOTheme.spaceMd) {
                            Image(systemName: "gamecontroller.fill")
                                .font(.system(size: 40))
                                .foregroundStyle(BMOTheme.textSecondary)
                            Text("No Cartridges Yet")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(BMOTheme.textPrimary)
                            Text("Tap the + to create a new media cartridge.")
                                .font(.caption)
                                .foregroundStyle(BMOTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                    } else {
                        LazyVGrid(columns: columns, spacing: 16) {
                            ForEach(cartridgeStore.cartridges) { cartridge in
                                NavigationLink(destination: CartridgeDetailView(cartridge: cartridge).environmentObject(cartridgeStore)) {
                                    CartridgeCardView(cartridge: cartridge)
                                }
                            }
                        }
                        .padding(.horizontal, BMOTheme.spaceLg)
                    }
                }
                .padding(.vertical, BMOTheme.spaceLg)
                .padding(.bottom, BMOTheme.bottomNavInset)
            }
            .bmoBackground()
            .navigationTitle("Cartridges")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingNewCartridgeSheet) {
                newCartridgeSheet
            }
        }
    }
    
    private var newCartridgeSheet: some View {
        NavigationStack {
            VStack(spacing: 20) {
                TextField("Cartridge Name", text: $newCartridgeName)
                    .textFieldStyle(.roundedBorder)
                    .padding()
                
                Button {
                    if !newCartridgeName.isEmpty {
                        cartridgeStore.cartridges.append(Cartridge(name: newCartridgeName))
                        cartridgeStore.save()
                        newCartridgeName = ""
                        showingNewCartridgeSheet = false
                    }
                } label: {
                    Text("Create")
                        .font(.headline)
                        .foregroundColor(BMOTheme.bgDark)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(BMOTheme.accentYellow)
                        .cornerRadius(8)
                }
                .padding(.horizontal)
                
                Spacer()
            }
            .bmoBackground()
            .navigationTitle("New Cartridge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showingNewCartridgeSheet = false }
                        .foregroundStyle(BMOTheme.textSecondary)
                }
            }
        }
        .presentationDetents([.medium])
    }
    
    private func playCartridge(_ cartridge: Cartridge) {
        let mediaFiles = cartridge.mediaIDs.compactMap { id in
            libraryViewModel.mediaFiles.first(where: { $0.id == id })
        }
        if let first = mediaFiles.first {
            playerViewModel.play(media: first, in: mediaFiles)
        }
    }
}

struct CartridgeCardView: View {
    let cartridge: Cartridge
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                Rectangle()
                    .fill(BMOTheme.surfaceTeal.opacity(0.15))
                    .aspectRatio(1, contentMode: .fit)
                
                Image(systemName: cartridge.systemIcon)
                    .font(.system(size: 40))
                    .foregroundStyle(BMOTheme.mint)
            }
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(BMOTheme.surfaceTeal.opacity(0.3), lineWidth: 1)
            )
            
            Text(cartridge.name)
                .font(.headline.weight(.bold))
                .foregroundStyle(BMOTheme.textPrimary)
                .lineLimit(1)
            
            Text("\(cartridge.mediaIDs.count) items")
                .font(.caption)
                .foregroundStyle(Color.gray.opacity(0.8))
        }
    }
}

struct CartridgeDetailView: View {
    let cartridge: Cartridge
    @EnvironmentObject private var libraryViewModel: LibraryViewModel
    @EnvironmentObject private var cartridgeStore: CartridgeStore
    @Environment(PlayerViewModel.self) private var playerViewModel
    
    var body: some View {
        let mediaFiles = cartridge.mediaIDs.compactMap { id in
            libraryViewModel.mediaFiles.first(where: { $0.id == id })
        }
        
        ZStack {
            Color.clear.bmoBackground()
            
            if mediaFiles.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "gamecontroller.fill")
                        .font(.system(size: 60))
                        .foregroundStyle(BMOTheme.mint.opacity(0.5))
                    Text("Empty Cartridge")
                        .font(.headline)
                        .foregroundStyle(BMOTheme.textPrimary)
                    Text("Add media from your library or BMO-Tube.")
                        .font(.subheadline)
                        .foregroundStyle(Color.gray.opacity(0.8))
                }
            } else {
                List {
                    ForEach(mediaFiles) { media in
                        Button {
                            playerViewModel.play(media: media, in: mediaFiles)
                        } label: {
                            MediaCardView(
                                media: media,
                                isCurrent: playerViewModel.currentMedia?.id == media.id,
                                isPlaying: playerViewModel.currentMedia?.id == media.id && playerViewModel.isPlaying
                            )
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear)
                        .listRowSeparatorTint(Color.white.opacity(0.1))
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                cartridgeStore.removeMedia(media.id, from: cartridge.id)
                            } label: {
                                Label("Remove", systemImage: "trash")
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .padding(.bottom, BMOTheme.bottomNavInset)
            }
        }
        .navigationTitle(cartridge.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
