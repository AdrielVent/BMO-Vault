import SwiftUI

public struct BMOWifiServerDashboard: View {
    @State private var isServerActive = false
    @State private var serverEndpoint: String?
    
    public init() {}
    
    public var body: some View {
        VStack(spacing: 24) {
            
            // Header
            VStack(spacing: 8) {
                Image(systemName: "wifi.router.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(Color.bmoYellow)
                
                Text("BMO VAULT INTAKE")
                    .font(.title2.weight(.black))
                    .foregroundStyle(Color.bmoCream)
                
                Text("Start the local offline server to drag-and-drop media directly from your computer.")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color.bmoCream.opacity(0.8))
            }
            .padding(.top, 20)
            
            // Retro Panel
            VStack(spacing: 20) {
                HStack {
                    Text("Server Status")
                        .font(.headline)
                        .foregroundStyle(Color.bmoScreenInk)
                    Spacer()
                    Toggle("", isOn: $isServerActive)
                        .labelsHidden()
                        .tint(Color.bmoActionBlue)
                        .onChange(of: isServerActive) { _, newValue in
                            handleServerToggle(isActive: newValue)
                        }
                }
                
                if isServerActive {
                    Divider().background(Color.bmoScreenInk.opacity(0.3))
                    
                    VStack(spacing: 12) {
                        Text("ACTIVE ENDPOINT")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.bmoScreenInk.opacity(0.7))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        
                        HStack {
                            Text(serverEndpoint ?? "Searching for IP...")
                                .font(.system(.body, design: .monospaced).weight(.bold))
                                .foregroundStyle(Color.bmoScreenInk)
                            
                            Spacer()
                            
                            if serverEndpoint != nil {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Color.bmoActionBlue)
                            } else {
                                ProgressView()
                                    .tint(Color.bmoScreenInk)
                            }
                        }
                        .padding(14)
                        .background(Color.white.opacity(0.4))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
            .padding(24)
            .background(Color.bmoScreenTeal)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Color.bmoScreenInk.opacity(0.2), lineWidth: 2)
            )
            
            Spacer()
        }
        .padding(20)
        .background(Color.bmoDeepBackground.ignoresSafeArea())
        .navigationTitle("Network Import")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            // Safety: shutdown server when navigating away to save battery
            if isServerActive {
                isServerActive = false
                handleServerToggle(isActive: false)
            }
        }
    }
    
    private func handleServerToggle(isActive: Bool) {
        Task {
            let manager = BMOWifiServerManager()
            if isActive {
                do {
                    try await manager.startServer()
                    // Fetch IP address after a brief delay to allow network bindings
                    try await Task.sleep(nanoseconds: 500_000_000)
                    let ip = await manager.getLocalIPAddress()
                    await MainActor.run {
                        self.serverEndpoint = ip
                    }
                } catch {
                    print("Failed to start server: \\(error)")
                    await MainActor.run {
                        self.isServerActive = false
                        self.serverEndpoint = nil
                    }
                }
            } else {
                await manager.stopServer()
                await MainActor.run {
                    self.serverEndpoint = nil
                }
            }
        }
    }
}

#if DEBUG_PREVIEWS
#Preview {
    NavigationStack {
        BMOWifiServerDashboard()
    }
}
#endif
