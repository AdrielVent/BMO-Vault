import SwiftUI

struct CartridgeTileView: View {
    let cartridge: Cartridge
    let itemCount: Int

    @State private var tiltAngleX: CGFloat = 0
    @State private var tiltAngleY: CGFloat = 0
    @State private var glowOpacity: CGFloat = 0
    @State private var scale: CGFloat = 1

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Holographic gradient base
                LinearGradient(
                    gradient: Gradient(colors: [
                        BMOTheme.surfaceTeal.opacity(0.4),
                        BMOTheme.mint.opacity(0.2),
                        BMOTheme.accentYellow.opacity(0.15)
                    ]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                // Shimmer lines for holographic effect
                Canvas { context, _ in
                    for i in stride(from: -geo.size.height, through: geo.size.width, by: 40) {
                        var path = Path()
                        path.move(to: CGPoint(x: i, y: 0))
                        path.addLine(to: CGPoint(x: i + geo.size.height, y: geo.size.height))
                        context.stroke(
                            path,
                            with: .color(Color.white.opacity(0.08)),
                            lineWidth: 1
                        )
                    }
                }
                .opacity(0.6)

                // Main card content
                VStack(alignment: .leading, spacing: 12) {
                    // Icon badge with glow
                    ZStack {
                        Circle()
                            .fill(BMOTheme.mint.opacity(0.2))
                            .blur(radius: glowOpacity * 12)
                            .frame(width: 80, height: 80)

                        Image(systemName: cartridge.systemIcon)
                            .font(.system(size: 36, weight: .medium))
                            .foregroundStyle(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        BMOTheme.mint,
                                        BMOTheme.accentYellow.opacity(0.8)
                                    ]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                    .frame(height: 60)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(cartridge.name)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(BMOTheme.textPrimary)
                            .lineLimit(2)

                        HStack(spacing: 4) {
                            Image(systemName: "square.grid.2x2")
                                .font(.caption2)
                            Text("\(itemCount) items")
                                .font(.caption)
                        }
                        .foregroundStyle(BMOTheme.textSecondary)
                    }

                    Spacer()

                    // Depth indicator: fills proportionally, capped at 20 items
                    GeometryReader { barGeo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.white.opacity(0.1))

                            RoundedRectangle(cornerRadius: 4)
                                .fill(
                                    LinearGradient(
                                        gradient: Gradient(colors: [
                                            BMOTheme.surfaceTeal,
                                            BMOTheme.mint
                                        ]),
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: barGeo.size.width * min(CGFloat(itemCount) / 20.0, 1.0))
                        }
                    }
                    .frame(height: 3)
                }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

                // Premium border with gradient
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                BMOTheme.accentYellow.opacity(0.4),
                                BMOTheme.mint.opacity(0.2),
                                BMOTheme.surfaceTeal.opacity(0.3)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
                    .opacity(1 + glowOpacity * 0.3)

                // Glow overlay on interaction
                RoundedRectangle(cornerRadius: 16)
                    .fill(BMOTheme.mint.opacity(glowOpacity * 0.15))
            }
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    updateTilt(for: location, in: geo)
                    withAnimation(.easeOut(duration: 0.2)) {
                        glowOpacity = 1
                        scale = 1.02
                    }
                case .ended:
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                        tiltAngleX = 0
                        tiltAngleY = 0
                        glowOpacity = 0
                        scale = 1
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .rotation3DEffect(
            .degrees(tiltAngleX),
            axis: (x: 0, y: 1, z: 0)
        )
        .rotation3DEffect(
            .degrees(tiltAngleY),
            axis: (x: 1, y: 0, z: 0)
        )
        .scaleEffect(scale)
        .shadow(color: BMOTheme.mint.opacity(glowOpacity * 0.4), radius: glowOpacity * 12, x: 0, y: glowOpacity * 8)
        .cornerRadius(16)
    }

    private func updateTilt(for location: CGPoint, in geo: GeometryProxy) {
        let centerX = geo.size.width / 2
        let centerY = geo.size.height / 2

        let deltaX = location.x - centerX
        let deltaY = location.y - centerY

        let maxDistance = max(geo.size.width, geo.size.height) / 2

        let normalizedX = deltaX / maxDistance
        let normalizedY = deltaY / maxDistance

        withAnimation(.easeOut(duration: 0.1)) {
            tiltAngleY = normalizedX * 12
            tiltAngleX = -normalizedY * 12
        }
    }
}

#Preview {
    let sampleCartridge = Cartridge(
        name: "Retro Arcade",
        description: "Classic arcade games",
        systemIcon: "gamecontroller.fill",
        mediaIDs: [UUID(), UUID(), UUID()]
    )

    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 16) {
            CartridgeTileView(cartridge: sampleCartridge, itemCount: 3)
            CartridgeTileView(cartridge: sampleCartridge, itemCount: 7)
            CartridgeTileView(cartridge: sampleCartridge, itemCount: 12)
            CartridgeTileView(cartridge: sampleCartridge, itemCount: 15)
        }
        .padding(16)
    }
    .bmoBackground()
}
