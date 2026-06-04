import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var libraryViewModel: LibraryViewModel
    @State private var showingFormatConfirm = false
    
    // New Settings Properties
    @AppStorage("audioQuality") private var audioQuality: String = "High"
    @AppStorage("apiSyncFrequency") private var apiSyncFrequency: String = "On Launch"
    @AppStorage("autoPruneDays") private var autoPruneDays: Int = 0
    @AppStorage("cacheThreshold") private var cacheThreshold: Int = 5
    @AppStorage("showAddFilesButton") private var showAddFilesButton: Bool = false
    
    @State private var cacheFootprint: String = "Calculating..."
    @State private var cacheSizeBytes: Int64 = 0
    
    var cachePercentage: Double {
        let maxBytes = Int64(cacheThreshold) * 1024 * 1024 * 1024
        guard maxBytes > 0 else { return 0 }
        return min(Double(cacheSizeBytes) / Double(maxBytes), 1.0)
    }
    
    var body: some View {
        NavigationStack {
            List {
                Section("Data & Streaming") {
                    Picker("Audio Quality", selection: $audioQuality) {
                        Text("High (320kbps)").tag("High")
                        Text("Medium (128kbps)").tag("Medium")
                        Text("Low (Data Saver)").tag("Low")
                    }
                    
                    Picker("YouTube Sync Frequency", selection: $apiSyncFrequency) {
                        Text("On Launch").tag("On Launch")
                        Text("Every 1 Hour").tag("Every 1 Hour")
                        Text("Manual Only").tag("Manual Only")
                    }
                }
                
                Section("Cache Management") {
                    Picker("Max Cache Size", selection: $cacheThreshold) {
                        Text("1 GB").tag(1)
                        Text("5 GB").tag(5)
                        Text("10 GB").tag(10)
                    }
                    
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Storage Used")
                                .font(.caption)
                            Spacer()
                            Text("\(cacheFootprint) / \(cacheThreshold) GB")
                                .font(.caption.monospacedDigit())
                        }
                        
                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color.bmoScreenInk.opacity(0.2))
                                
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(cachePercentage > 0.9 ? Color.red : Color.bmoActionBlue)
                                    .frame(width: max(0, geometry.size.width * CGFloat(cachePercentage)))
                                    .animation(.spring(), value: cachePercentage)
                            }
                        }
                        .frame(height: 8)
                    }
                    .padding(.vertical, 4)
                    
                    Button(role: .destructive) {
                        showingFormatConfirm = true
                    } label: {
                        Label("Clear Cached Media", systemImage: "trash.fill")
                            .foregroundStyle(Color.red)
                    }
                }
                
                Section("Smart Clean") {
                    Picker("Auto-delete videos", selection: $autoPruneDays) {
                        Text("Never").tag(0)
                        Text("After 7 days").tag(7)
                        Text("After 30 days").tag(30)
                    }
                }
                
                Section("UI Preferences") {
                    Toggle("Show 'Add Files' Button", isOn: $showAddFilesButton)
                        .tint(Color.bmoActionBlue)
                }
            }
            .scrollContentBackground(.hidden)
            .safeAreaInset(edge: .bottom) {
                Color.clear.frame(height: 84)
            }
            .background(Color.bmoDeepBackground.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.bmoDeepBackground, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .confirmationDialog("Are you sure you want to clear all downloaded media?", isPresented: $showingFormatConfirm, titleVisibility: .visible) {
                Button("Clear Cache", role: .destructive) {
                    BMOSoundManager.shared.playDeleteHaptic()
                    BMOSoundManager.shared.playSound(named: "well hello there")
                    Task {
                        await libraryViewModel.formatDrive()
                        calculateCacheFootprint()
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .onAppear {
                calculateCacheFootprint()
            }
        }
    }
    
    private func calculateCacheFootprint() {
        DispatchQueue.global(qos: .userInitiated).async {
            let fileManager = FileManager.default
            let urls = [fileManager.bmoDocumentsDirectory]
            var size: Int64 = 0
            
            for url in urls {
                let enumerator = fileManager.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey])
                while let fileURL = enumerator?.nextObject() as? URL {
                    if let resourceValues = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
                       let fileSize = resourceValues.fileSize {
                        size += Int64(fileSize)
                    }
                }
            }
            
            let formatter = ByteCountFormatter()
            formatter.allowedUnits = [.useMB, .useGB]
            formatter.countStyle = .file
            let sizeString = formatter.string(fromByteCount: size)
            
            DispatchQueue.main.async {
                self.cacheSizeBytes = size
                self.cacheFootprint = sizeString
            }
        }
    }
}

#if DEBUG_PREVIEWS
#Preview {
    SettingsView()
        .environmentObject(LibraryViewModel())
}
#endif
