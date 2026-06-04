import SwiftUI

struct BMOBezelView<Content: View>: View {
    private let padding: CGFloat
    private let content: Content

    init(padding: CGFloat = 18, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .fill(Color.bmoScreen)
                    .shadow(color: .bmoScreenGlow.opacity(0.34), radius: 18)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .strokeBorder(Color.black.opacity(0.78), lineWidth: 4)
            )
            .foregroundStyle(Color.bmoScreenInk)
    }
}

#if DEBUG_PREVIEWS
#Preview {
    BMOBezelView {
        Text("BMO Vault")
            .font(.largeTitle.bold())
    }
    .padding()
    .background(Color.bmoDeepBackground)
}

#endif
