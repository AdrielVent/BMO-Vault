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
    
    @StateObject private var libraryViewModel: LibraryViewModel
    @StateObject private var playerViewModel: PlayerViewModel

    @StateObject private var tagsViewModel: TagsViewModel
    @StateObject private var youtubeViewModel: YouTubeViewModel
    @StateObject private var youtubeAuthService: YouTubeAuthService

    init() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.allowBluetoothHFP, .allowAirPlay])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Failed to set audio session category: \(error)")
        }
        
        let library = LibraryViewModel()
        _libraryViewModel = StateObject(wrappedValue: library)
        _playerViewModel = StateObject(wrappedValue: PlayerViewModel())

        _tagsViewModel = StateObject(wrappedValue: TagsViewModel())
        _youtubeViewModel = StateObject(wrappedValue: YouTubeViewModel(libraryViewModel: library))
        _youtubeAuthService = StateObject(wrappedValue: YouTubeAuthService())
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(libraryViewModel)
                .environmentObject(playerViewModel)

                .environmentObject(tagsViewModel)
                .environmentObject(youtubeViewModel)
                .environmentObject(youtubeAuthService)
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
                TabView(selection: $selectedTab) {
                    LibraryView()
                        .safeAreaInset(edge: .bottom) {
                            GlobalMiniPlayer(showFullPlayer: $showFullPlayer)
                        }
                        .tabItem {
                            Label("Library", systemImage: "music.note.list")
                        }
                        .tag(RootTab.library)

                    MusicView()
                        .safeAreaInset(edge: .bottom) {
                            GlobalMiniPlayer(showFullPlayer: $showFullPlayer)
                        }
                        .tabItem {
                            Label("Music", systemImage: "music.note.list")
                        }
                        .tag(RootTab.music)

                    SettingsView()
                        .safeAreaInset(edge: .bottom) {
                            GlobalMiniPlayer(showFullPlayer: $showFullPlayer)
                        }
                        .tabItem {
                            Label("Settings", systemImage: "gearshape.fill")
                        }
                        .tag(RootTab.settings)
                }
                .toolbarBackground(BMOTheme.bgDark, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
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

private struct BMOSplashScreen: View {
    let onFinish: () -> Void
    @State private var displayedText = ""
    let fullText = "BMO OS v19.10...\nMEMORY OK...\nRETRIEVING VAULT...\nHELLO!"
    
    var body: some View {
        ZStack {
            BMOTheme.bgDark.ignoresSafeArea()
            
            VStack(alignment: .leading) {
                Text(displayedText)
                    .font(.custom("Menlo-Bold", size: 18))
                    .foregroundColor(BMOTheme.surfaceTeal)
                    .multilineTextAlignment(.leading)
                    .shadow(color: BMOTheme.surfaceTeal, radius: 2)
                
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
