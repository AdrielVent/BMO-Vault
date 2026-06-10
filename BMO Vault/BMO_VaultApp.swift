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
    
    @State private var libraryViewModel: LibraryViewModel
    @State private var playerViewModel: PlayerViewModel

    @State private var tagsViewModel: TagsViewModel
    @State private var youtubeViewModel: YouTubeViewModel
    @State private var youtubeAuthService: YouTubeAuthService
    @State private var cartridgeStore: CartridgeStore

    init() {
        let library = LibraryViewModel()
        _libraryViewModel = State(wrappedValue: library)
        _playerViewModel = State(wrappedValue: PlayerViewModel())

        _tagsViewModel = State(wrappedValue: TagsViewModel())
        _youtubeViewModel = State(wrappedValue: YouTubeViewModel(libraryViewModel: library))
        _youtubeAuthService = State(wrappedValue: YouTubeAuthService())
        _cartridgeStore = State(wrappedValue: CartridgeStore())
        
        // Lightweight launch.
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .animation(BMOTheme.themeTransition, value: bmoTheme)
                .environment(libraryViewModel)
                .environment(playerViewModel)
                .environment(tagsViewModel)
                .environment(youtubeViewModel)
                .environment(youtubeAuthService)
                .environment(cartridgeStore)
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
    @AppStorage("bmoTheme") private var bmoTheme: String = "Classic BMO"

    var body: some View {
        ZStack {
            Color.clear
                .bmoBackground()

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
                    BMOCommandDock(
                        selectedTab: $selectedTab,
                        showFullPlayer: $showFullPlayer
                    )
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
        .preferredColorScheme(BMOThemeMode.from(bmoTheme) == .aero ? .light : .dark)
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

/// Single floating command dock: the active mini-player and primary tab
/// navigation share one translucent glass capsule. Content slides underneath;
/// an ultra-fine perimeter line keeps it legible without a heavy shadow mask.
private struct BMOCommandDock: View {
    @Binding var selectedTab: RootTab
    @Binding var showFullPlayer: Bool
    @Environment(PlayerViewModel.self) private var playerViewModel
    @AppStorage("bmoTheme") private var bmoTheme: String = "Classic BMO"

    private var hasMiniPlayer: Bool {
        playerViewModel.currentMedia != nil
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: hasMiniPlayer ? 26 : 30, style: .continuous)

        VStack(spacing: 0) {
            if hasMiniPlayer {
                GlobalMiniPlayer(showFullPlayer: $showFullPlayer)

                Rectangle()
                    .fill(Color.white.opacity(0.14))
                    .frame(height: 0.5)
            }

            HStack(spacing: 0) {
                Spacer()
                TabButton(icon: "house.fill", isSelected: selectedTab == .library) { selectedTab = .library }
                Spacer()
                TabButton(icon: "gamecontroller.fill", isSelected: selectedTab == .music) { selectedTab = .music }
                Spacer()
                TabButton(icon: "gearshape.fill", isSelected: selectedTab == .settings) { selectedTab = .settings }
                Spacer()
            }
            .padding(.vertical, 10)
        }
        .background(.ultraThinMaterial, in: shape)
        .overlay(shape.strokeBorder(Color.white.opacity(0.28), lineWidth: 0.75))
        .padding(.horizontal, BMOTheme.spaceLg)
        .padding(.bottom, BMOTheme.spaceMd)
        .animation(BMOTheme.themeTransition, value: bmoTheme)
        .animation(BMOTheme.themeTransition, value: hasMiniPlayer)
    }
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
        Task { @MainActor in
            for char in fullText {
                displayedText.append(char)
                BMOSoundManager.shared.playClick()
                try? await Task.sleep(for: .milliseconds(50))
            }

            try? await Task.sleep(for: .seconds(1))
            onFinish()
        }
    }
}
