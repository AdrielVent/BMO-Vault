import SwiftUI

private struct RoundedHUDModifier: ViewModifier {
    @AppStorage("bmoTheme") private var theme: String = "BMO Green"
    
    func body(content: Content) -> some View {
        if theme == "BMO Aero" {
            content
                .padding(14)
                .background(
                    ZStack {
                        Color.white.opacity(0.3)
                        LinearGradient(colors: [Color.white.opacity(0.7), Color.white.opacity(0.1)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(LinearGradient(colors: [.white, .white.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5)
                )
                .shadow(color: Color(red: 0, green: 0.3, blue: 0.6).opacity(0.15), radius: 10, y: 5)
                .foregroundStyle(Color.black.opacity(0.8))
        } else {
            content
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.bmoPanel)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.black.opacity(0.55), lineWidth: 2)
                )
                .foregroundStyle(Color.bmoCream)
        }
    }
}

extension View {
    func roundedHUD() -> some View {
        modifier(RoundedHUDModifier())
    }
}
