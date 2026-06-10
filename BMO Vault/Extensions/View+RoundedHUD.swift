import SwiftUI

/// Row/HUD container — padding plus the active theme's card architecture,
/// with theme-correct foreground text color.
private struct RoundedHUDModifier: ViewModifier {
    @AppStorage("bmoTheme") private var theme: String = "Classic BMO"

    func body(content: Content) -> some View {
        let mode = BMOThemeMode.from(theme)
        content
            .padding(14)
            .bmoCard(cornerRadius: 16)
            .foregroundStyle(mode == .aero ? BMOTheme.textPrimary : Color.bmoCream)
    }
}

extension View {
    func roundedHUD() -> some View {
        modifier(RoundedHUDModifier())
    }
}
