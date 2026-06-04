import Foundation

/// A centralized configuration file for BMO Vault.
/// Instruct your friends to replace these values with their own Google Cloud Console credentials
/// before compiling the app.
public struct BMOConfig {
    
    // MARK: - YouTube API v3 Key
    // Used for searching YouTube videos. Needs the "YouTube Data API v3" enabled.
    public static let youtubeAPIKey = "AIzaSyCJ1z2WyHWQcX7DrRpeE3ryYeoAKvqWRAI"
    
    // MARK: - OAuth 2.0 Client ID
    // Used for authenticating users to access their Liked Videos and Subscriptions.
    // Must be an iOS Client ID with the app's bundle identifier.
    public static let youtubeClientID = "99005908264-ve082n0qjlnscvotmr92m1ekooko8n0s.apps.googleusercontent.com"
}
