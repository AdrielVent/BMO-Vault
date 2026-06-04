import SwiftUI

private struct RoundedHUDModifier: ViewModifier {
    func body(content: Content) -> some View {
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

extension View {
    func roundedHUD() -> some View {
        modifier(RoundedHUDModifier())
    }
}
