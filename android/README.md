# BMO Vault for Android

Native Android port of **BMO Vault** — Kotlin, Jetpack Compose, Media3/ExoPlayer, and bring-your-own-key YouTube search.

## Download (easiest for friends)

1. Open **[GitHub Releases](https://github.com/AdrielVent/BMO-Vault/releases)** for this repo.
2. Under **Latest**, open **BMO Vault Android (Latest · v1.0.0)**.
3. Download **`BMO-Vault-android.apk`**.
4. Install (see below).

> **Direct link:**  
> `https://github.com/AdrielVent/BMO-Vault/releases/tag/android-latest`

## Install on your phone

| Step | Action |
|------|--------|
| 1 | Download `BMO-Vault-android.apk` |
| 2 | **Settings → Security** → allow installs from your browser/files app |
| 3 | Open the APK → **Install** |

Verify integrity (optional):

```bash
sha256sum -c BMO-Vault-android.apk.sha256
```

## First launch — YouTube API key

BMO Vault does **not** ship with a YouTube key. You bring your own:

1. [Google Cloud Console](https://console.cloud.google.com/) → create project → enable **YouTube Data API v3** → create API key.
2. Open BMO Vault → **Settings** (bottom dock) → paste key → **Save**.
3. Key is encrypted on-device via `EncryptedSharedPreferences`.

Without a key, the app shows a gate screen until you configure one.

## Themes

| Theme | Look |
|-------|------|
| **Classic BMO** | Deep forest `#07140E`, mint panels, blocky borders, yellow/blue controls |
| **Dark Void** | Obsidian `#0A0A0C`, charcoal `#16161A`, soft shadows |
| **BMO Aero ✨** | Animated Frutiger mesh, glass cards, white reflection borders |

Switch themes in **Settings**.

## Build locally

Requires **JDK 17** and Android SDK 35.

```bash
cd android
export JAVA_HOME=$(/usr/libexec/java_home -v 17)   # macOS
./gradlew assembleRelease
# Output: app/build/outputs/apk/release/app-release.apk
```

## CI / releases

Pushes to **`main`** and tags **`v*`** run [`.github/workflows/android.yml`](../.github/workflows/android.yml):

- Ubuntu, JDK 17, cached Gradle + Android SDK  
- `./gradlew assembleRelease` with CI signing keystore  
- Publishes **`BMO-Vault-android.apk`** + SHA256 checksum to GitHub Releases  

| Trigger | Release tag | Notes |
|---------|-------------|--------|
| Push to `main` | `android-latest` | Rolling “give this to your friend” build |
| Tag `v1.0.0` | `v1.0.0` | Versioned stable release |
| Manual | Actions → Run workflow | One-off build |

## Architecture

```
app/src/main/java/com/goldengoalsoccer/bmovault/
├── ui/theme/           BMOThemeMode, Aero mesh, Material3
├── ui/components/      BMOCard, BMOCommandDock, BMOBackground
├── ui/screens/         Library, Cartridges, Settings, API gate
├── data/               SecurePreferences (BYOK)
├── data/youtube/       YouTubeApiClient (runtime key)
├── playback/           ExoPlayer foreground service
└── viewmodel/          StateFlow ViewModels
```

Package ID: `com.goldengoalsoccer.bmovault` · minSdk 26
