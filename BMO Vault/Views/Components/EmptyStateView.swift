import SwiftUI

/// Unified BMO-styled empty state used across the app
/// (empty library, empty playlists, empty bookmarks, etc.).
struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    var iconColor: Color = BMOTheme.accentYellow

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 38, weight: .bold))
                .foregroundStyle(iconColor)

            Text(title)
                .font(.headline)
                .foregroundColor(BMOTheme.textPrimary)

            Text(message)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(BMOTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Color.white.opacity(0.05))
        .cornerRadius(BMOTheme.radiusCard)
        .padding(.horizontal, BMOTheme.spaceLg)
    }
}
