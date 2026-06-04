import SwiftUI

struct WaveformView: View {
    var isActive: Bool
    var barCount = 28

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let spacing: CGFloat = 4
            let barWidth = max(3, (width - spacing * CGFloat(barCount - 1)) / CGFloat(barCount))

            HStack(alignment: .center, spacing: spacing) {
                ForEach(0..<barCount, id: \.self) { index in
                    RoundedRectangle(cornerRadius: barWidth / 2, style: .continuous)
                        .fill(index % 3 == 0 ? Color.bmoActionBlue : Color.bmoGreenButton)
                        .frame(width: barWidth, height: barHeight(index: index, maxHeight: proxy.size.height))
                        .opacity(isActive ? 1 : 0.62)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityHidden(true)
    }

    private func barHeight(index: Int, maxHeight: CGFloat) -> CGFloat {
        let wave = abs(sin(Double(index) * 0.55))
        let normalized = 0.24 + wave * (isActive ? 0.72 : 0.38)
        return max(8, maxHeight * normalized)
    }
}

#if DEBUG_PREVIEWS
#Preview {
    WaveformView(isActive: true)
        .frame(height: 80)
        .padding()
        .background(Color.bmoScreen)
}

#endif
