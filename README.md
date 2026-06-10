# BMO Vault

Personal offline media player with YouTube search, three visual themes, and background playback.

| Platform | Status |
|----------|--------|
| **iOS** | SwiftUI · iOS 17+ |
| **Android** | Kotlin + Jetpack Compose · [android/README.md](android/README.md) |

## Android — download for friends

After the first push to `main`, grab the APK from **[GitHub Releases → android-latest](https://github.com/AdrielVent/BMO-Vault/releases/tag/android-latest)**:

1. Download **`BMO-Vault-android.apk`**
2. Allow installs from your browser (Settings → Security)
3. Install → open **Settings** in the app → paste your **YouTube Data API v3** key

Full install guide: [android/README.md](android/README.md)

---

Phase 1 creates the compile-ready SwiftUI skeleton for a personal offline media player. The app stores library metadata with Codable JSON rather than SwiftData because the library must be shared cleanly between the main app and Share Extension through an App Group container, and JSON keeps the first storage layer explicit, portable, easy to back up, and simple to migrate.

## Manual Xcode setup

1. Open `BMO Vault.xcodeproj`.
2. Select the `BMO Vault` project, then select the `BMO Vault` app target.
3. In Signing & Capabilities, choose your Apple development team.
4. Add Background Modes and check `Audio, AirPlay, and Picture in Picture`.
5. Add App Groups and enable `group.com.bmovault.shared` on both `BMO Vault` and `BMOShareExtension`.
6. The app target already points to `BMO Vault/SupportingFiles/Info.plist`.
7. The app and extension targets already point to `BMO Vault/SupportingFiles/entitlements.plist`.
8. The app uses the plist `UILaunchScreen` color setup for full-screen launch sizing. `LaunchScreen.storyboard` remains in the navigator as reference material, but it is not part of the build resources.

## Exact main Info.plist entries

- `UIBackgroundModes` = `audio`
- `UIFileSharingEnabled` = `YES`
- `LSSupportsOpeningDocumentsInPlace` = `YES`
- `NSPhotoLibraryAddUsageDescription` = `BMO Vault can export selected media or artwork to your photo library when you choose.`
- No microphone or camera privacy strings are included.

## Share Extension target notes

1. Add a Share Extension target named `BMOShareExtension`.
2. Add the files in `BMO Vault/ShareExtension` to that target.
3. Share these main app files with the extension target as well: `Models`, `ViewModels/ShareExtensionViewModel.swift`, `Extensions`, and `Views/Components`.
4. Set the extension `Info.plist File` build setting to `BMO Vault/ShareExtension/Info.plist`.
5. Set the extension `Code Signing Entitlements` build setting to `BMO Vault/ShareExtension/BMOShareExtension.entitlements`.
6. Add the same App Group: `group.com.bmovault.shared`.
7. The activation rule is a real predicate for file URLs, audio, movie, and web URLs, not a broad always-on predicate.

## Compliance boundary

BMO Vault is only for locally owned or legally obtained files. URL items are stored as bookmark metadata only and always open online through Safari or the official app.

## Phase 2 implementation

- `BMO Vault/Models/LibrarySnapshot.swift` stores versioned library metadata.
- `BMO Vault/Models/MediaImportReport.swift` reports imports, duplicates, and failures to the UI.
- `BMO Vault/Services/MediaLibrary.swift` copies supported local files into the App Group `Media` directory, saves `Library/library.json`, and skips duplicates by SHA-256 hash or filename plus file size.
- `BMO Vault/Services/MetadataService.swift` reads title, artist, album, duration, and artwork data with `AVURLAsset`.
- `BMO Vault/Views/ImportView.swift` uses SwiftUI `fileImporter` for MP3, M4A, AAC, WAV, MP4, and MOV files.
- Original files are never edited; BMO Vault only reads them and writes copied files into its own container.

## Phase 3 implementation

- `BMO Vault/Models/PlaybackMode.swift` defines repeat modes.
- `BMO Vault/Services/PlaybackService.swift` owns the shared `AVPlayer`, local queue, play/pause, seek, skip, repeat, shuffle, audio-only state, item-ended handling, and interruption handling.
- `BMO Vault/Services/AudioSessionManager.swift` configures `AVAudioSession` with `.playback` so owned local media can continue while the app is backgrounded or the screen is locked.
- `BMO Vault/Services/NowPlayingService.swift` publishes lock-screen metadata and registers remote commands for play, pause, toggle, seek, skip forward, skip backward, next, and previous.
- `BMO Vault/ViewModels/PlayerViewModel.swift` bridges shared playback state into SwiftUI.
- `BMO Vault/Views/PlayerView.swift` renders video with `VideoPlayer` only when the current item is a video and Audio Only is off. In Audio Only mode no video view is rendered.
- `BMO Vault/Views/LibraryView.swift` starts playback from tapped local media cards.
