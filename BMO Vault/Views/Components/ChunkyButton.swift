import SwiftUI

struct ChunkyButton<Label: View>: View {
    var tint: Color
    var isProminent: Bool
    var action: () -> Void
    @ViewBuilder var label: () -> Label

    init(
        tint: Color = .bmoActionBlue,
        isProminent: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.tint = tint
        self.isProminent = isProminent
        self.action = action
        self.label = label
    }

    var body: some View {
        Button(action: action) {
            label()
                .font(.system(size: isProminent ? 26 : 20, weight: .black, design: .rounded))
                .frame(width: isProminent ? 74 : 58, height: isProminent ? 74 : 58)
                .background(tint, in: Circle())
                .overlay(
                    Circle()
                        .strokeBorder(Color.black.opacity(0.78), lineWidth: 4)
                )
                .shadow(color: .black.opacity(0.38), radius: 0, x: 0, y: 6)
                .foregroundStyle(.black)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
    }
}

#if DEBUG_PREVIEWS
#Preview {
    HStack {
        ChunkyButton(tint: .bmoYellow) {} label: {
            Image(systemName: "backward.fill")
        }
        ChunkyButton(tint: .bmoRed, isProminent: true) {} label: {
            Image(systemName: "play.fill")
        }
        ChunkyButton(tint: .bmoGreenButton) {} label: {
            Image(systemName: "forward.fill")
        }
    }
    .padding()
    .background(Color.bmoBody)
}

#endif
