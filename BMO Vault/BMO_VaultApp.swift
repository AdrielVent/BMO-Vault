import SwiftUI
import AVFoundation
import BackgroundTasks

class AppDelegate: NSObject, UIApplicationDelegate {
    var backgroundSessionCompletionHandler: (() -> Void)?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: "com.goldengoalsoccer.bmovault.autosync", using: nil) { task in
            // Background task logic would go here
            task.setTaskCompleted(success: true)
        }
        
        application.beginReceivingRemoteControlEvents()
        
        return true
    }

    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        backgroundSessionCompletionHandler = completionHandler
    }
}

@main
struct BMO_VaultApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @AppStorage("bmoTheme") private var bmoTheme: String = "Classic BMO"
    
    @StateObject private var libraryViewModel: LibraryViewModel
    @State private var playerViewModel: PlayerViewModel

    @StateObject private var tagsViewModel: TagsViewModel
    @StateObject private var youtubeViewModel: YouTubeViewModel
    @StateObject private var youtubeAuthService: YouTubeAuthService
    @StateObject private var cartridgeStore: CartridgeStore

    init() {
        let library = LibraryViewModel()
        _libraryViewModel = StateObject(wrappedValue: library)
        _playerViewModel = State(wrappedValue: PlayerViewModel())

        _tagsViewModel = StateObject(wrappedValue: TagsViewModel())
        _youtubeViewModel = StateObject(wrappedValue: YouTubeViewModel(libraryViewModel: library))
        _youtubeAuthService = StateObject(wrappedValue: YouTubeAuthService())
        _cartridgeStore = StateObject(wrappedValue: CartridgeStore())
        
        // Lightweight launch.
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .id(bmoTheme)
                .environmentObject(libraryViewModel)
                .environment(playerViewModel)
                .environmentObject(tagsViewModel)
                .environmentObject(youtubeViewModel)
                .environmentObject(youtubeAuthService)
                .environmentObject(cartridgeStore)
                .tint(BMOTheme.surfaceTeal)
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                    youtubeViewModel.appDelegate = appDelegate
                }
        }
    }
}

private struct RootTabView: View {
    @State private var selectedTab: RootTab = .library
    @State private var isBooting = true
    @State private var showFullPlayer = false

    var body: some View {
        ZStack {
            BMOTheme.bgDark
                .ignoresSafeArea()

            if isBooting {
                BMOSplashScreen {
                    withAnimation(.easeOut(duration: 0.5)) {
                        isBooting = false
                    }
                }
                .transition(.opacity)
                .zIndex(1)
            } else {
                Group {
                    switch selectedTab {
                    case .library:
                        LibraryView()
                    case .music:
                        CartridgesView()
                    case .settings:
                        SettingsView()
                    default:
                        EmptyView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaInset(edge: .bottom) {
                    VStack(spacing: 0) {
                        GlobalMiniPlayer(showFullPlayer: $showFullPlayer)
                            .padding(.bottom, 8)
                        
                        // Bottom Tab Bar
                        HStack(spacing: 0) {
                            Spacer()
                            TabButton(icon: "house.fill", isSelected: selectedTab == .library) { selectedTab = .library }
                            Spacer()
                            TabButton(icon: "gamecontroller.fill", isSelected: selectedTab == .music) { selectedTab = .music }
                            Spacer()
                            TabButton(icon: "gearshape.fill", isSelected: selectedTab == .settings) { selectedTab = .settings }
                            Spacer()
                        }
                        .padding(.vertical, 12)
                        .background(BMOTheme.bgDark.opacity(0.8))
                        .clipShape(Capsule())
                        .padding(.horizontal, BMOTheme.spaceLg)
                        .padding(.bottom, BMOTheme.spaceLg)
                    }
                }
                .onChange(of: selectedTab) { _, _ in
                    BMOSoundManager.shared.playClick()
                    UISelectionFeedbackGenerator().selectionChanged()
                }
                .fullScreenCover(isPresented: $showFullPlayer) {
                    PlayerView()
                }
            }
        }
        .preferredColorScheme(.dark)
        .onOpenURL { url in
            guard url.scheme?.lowercased() == "bmovault" else { return }

            switch url.host(percentEncoded: false)?.lowercased() ?? url.path.lowercased() {
            case "player", "/player":
                showFullPlayer = true
            case "music", "/music":
                selectedTab = .music
            case "settings", "/settings":
                selectedTab = .settings
            default:
                selectedTab = .library
            }
        }
    }
}

private enum RootTab: Hashable {
    case library
    case player
    case music
    case settings
}

private struct TabButton: View {
    let icon: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(isSelected ? BMOTheme.accentYellow : Color.gray)
                .padding(8)
                .background(isSelected ? Color.white.opacity(0.1) : Color.clear)
                .clipShape(Circle())
        }
    }
}

private struct BMOSplashScreen: View {
    let onFinish: () -> Void
    @State private var displayedText = ""
    let fullText = "BMO OS v19.10...\nMEMORY OK...\nRETRIEVING VAULT...\nHELLO!"
    
    /// Always-readable text color regardless of theme
    private var bootTextColor: Color {
        let theme = UserDefaults.standard.string(forKey: "bmoTheme") ?? "Classic BMO"
        switch theme {
        case "BMO Aero":
            // Aero has a light background — use dark navy for contrast
            return Color(red: 0/255, green: 48/255, blue: 100/255)
        case "Dark Void":
            // Near-black background — use bright green terminal text
            return Color(red: 0/255, green: 255/255, blue: 128/255)
        default:
            // Classic BMO dark background — use BMO mint green
            return Color(red: 43/255, green: 174/255, blue: 170/255)
        }
    }
    
    private var bootGlowColor: Color {
        let theme = UserDefaults.standard.string(forKey: "bmoTheme") ?? "Classic BMO"
        return theme == "BMO Aero" ? Color.clear : bootTextColor.opacity(0.4)
    }
    
    var body: some View {
        ZStack {
            Color.clear.bmoBackground()
            
            VStack(alignment: .leading) {
                Text(displayedText)
                    .font(.custom("Menlo-Bold", size: 18))
                    .foregroundColor(bootTextColor)
                    .multilineTextAlignment(.leading)
                    .shadow(color: bootGlowColor, radius: 4)
                
                Spacer()
            }
            .padding(40)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear {
            BMOSoundManager.shared.playSound(named: "Its BMO Time")
            typeWriter()
        }
    }
    
    private func typeWriter() {
        var charIndex = 0.0
        for char in fullText {
            DispatchQueue.main.asyncAfter(deadline: .now() + charIndex) {
                displayedText.append(char)
                BMOSoundManager.shared.playClick()
            }
            charIndex += 0.05
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + charIndex + 1.0) {
            onFinish()
        }
    }
}
