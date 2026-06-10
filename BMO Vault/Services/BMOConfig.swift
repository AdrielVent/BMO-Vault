import Foundation

/// Centralized configuration for BMO Vault.
///
/// Secrets are injected at build time from `Config/Development.xcconfig`
/// (gitignored) through build settings into Info.plist, then read here at
/// runtime. To set up a fresh checkout, copy
/// `Config/Development.xcconfig.template` to `Config/Development.xcconfig`
/// and fill in your own Google Cloud Console credentials.
public enum BMOConfig {

    // MARK: - YouTube API v3 Key
    // Used for searching YouTube videos. Needs the "YouTube Data API v3" enabled.
    public static let youtubeAPIKey = infoPlistString(for: "YOUTUBE_API_KEY")

    // MARK: - OAuth 2.0 Client ID
    // Used for authenticating users to access their Liked Videos and Subscriptions.
    // Must be an iOS Client ID with the app's bundle identifier.
    public static let youtubeClientID = infoPlistString(for: "YOUTUBE_CLIENT_ID")

    private static func infoPlistString(for key: String) -> String {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              !value.isEmpty,
              !value.hasPrefix("YOUR_") else {
            assertionFailure(
                "Missing \(key). Copy Config/Development.xcconfig.template to Config/Development.xcconfig and fill in your credentials."
            )
            return ""
        }
        return value
    }
}
