import SwiftUI

struct AudioOnlyToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.82)) {
                isOn.toggle()
            }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: isOn ? "headphones.circle.fill" : "display")
                    .font(.system(size: 28, weight: .black))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Audio Only")
                        .font(.headline.weight(.black))
                    Text(isOn ? "On" : "Off")
                        .font(.caption.weight(.semibold))
                }

                Spacer()

                Capsule()
                    .fill(isOn ? Color.bmoGreenButton : Color.bmoMutedTeal)
                    .frame(width: 54, height: 30)
                    .overlay(alignment: isOn ? .trailing : .leading) {
                        Circle()
                            .fill(Color.bmoCream)
                            .frame(width: 24, height: 24)
                            .padding(3)
                    }
            }
            .padding(16)
            .background(Color.bmoPanel, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.black.opacity(0.65), lineWidth: 3)
            )
            .foregroundStyle(Color.bmoCream)
        }
        .buttonStyle(.plain)
    }
}

#if DEBUG_PREVIEWS
#Preview {
    AudioOnlyToggle(isOn: .constant(true))
        .padding()
        .background(Color.bmoDeepBackground)
}

#endif
