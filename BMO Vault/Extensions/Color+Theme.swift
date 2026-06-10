import Foundation
import SwiftUI

extension Color {
    static let bmoBody = Color(red: 0.08, green: 0.66, blue: 0.58)
    static let bmoDeepBackground = Color(red: 0.03, green: 0.08, blue: 0.05)
    static let bmoPanel = Color(red: 0.09, green: 0.24, blue: 0.18)
    static let bmoMutedTeal = Color(red: 0.15, green: 0.50, blue: 0.47)
    static let bmoScreen = Color(red: 0.73, green: 0.93, blue: 0.80)
    static let bmoScreenInk = Color(red: 0.02, green: 0.08, blue: 0.07)
    static let bmoScreenGlow = Color(red: 0.52, green: 1.00, blue: 0.72)
    static let bmoCream = Color(red: 0.92, green: 0.96, blue: 0.88)
    static let bmoYellow = Color(red: 0.96, green: 0.82, blue: 0.24)
    static let bmoActionBlue = Color(red: 0.30, green: 0.56, blue: 0.90)
    static let bmoGreenButton = Color(red: 0.28, green: 0.92, blue: 0.42)
    static let bmoRed = Color(red: 0.94, green: 0.23, blue: 0.28)
    static let bmoScreenTeal = Color(red: 0.82, green: 0.94, blue: 0.92)

    init(bmoHex hex: String) {
        let cleanedHex = hex
            .trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
            .uppercased()

        var value: UInt64 = 0
        Scanner(string: cleanedHex).scanHexInt64(&value)

        let red: Double
        let green: Double
        let blue: Double

        switch cleanedHex.count {
        case 6:
            red = Double((value & 0xFF0000) >> 16) / 255
            green = Double((value & 0x00FF00) >> 8) / 255
            blue = Double(value & 0x0000FF) / 255
        default:
            red = 0.13
            green = 0.72
            blue = 0.65
        }

        self.init(red: red, green: green, blue: blue)
    }
}

// MARK: - Theme Mode

/// The three visual architectures of BMO Vault.
enum BMOThemeMode: String, CaseIterable {
    /// Premium retro handheld: midnight-forest canvas, matte mint blocks.
    case classic = "Classic BMO"
    /// High-end professional audio deck: obsidian + layered charcoal, monochrome.
    case darkVoid = "Dark Void"
    /// Frutiger Aero paradise: animated mesh sky, glossy plexiglass layers.
    case aero = "BMO Aero"

    static func from(_ raw: String?) -> BMOThemeMode {
        BMOThemeMode(rawValue: raw ?? "") ?? .classic
    }
}

// MARK: - Global Style Dictionary

public enum BMOTheme {
    static var mode: BMOThemeMode {
        .from(UserDefaults.standard.string(forKey: "bmoTheme"))
    }

    /// Background canvas per theme.
    /// Classic: deep midnight-forest green (#07140E).
    /// Dark Void: velvety obsidian black (#0A0A0C).
    /// Aero: pale aqua base that sits beneath the animated mesh.
    public static var bgDark: Color {
        switch mode {
        case .classic: return Color(bmoHex: "#07140E")
        case .darkVoid: return Color(bmoHex: "#0A0A0C")
        case .aero: return Color(red: 220/255, green: 240/255, blue: 255/255)
        }
    }

    /// Primary container fill.
    /// Classic: opaque matte mint block. Void: layered charcoal (#16161A).
    public static var cardSurface: Color {
        switch mode {
        case .classic: return Color(red: 0.11, green: 0.27, blue: 0.21)
        case .darkVoid: return Color(bmoHex: "#16161A")
        case .aero: return Color.white.opacity(0.30)
        }
    }

    public static var surfaceTeal: Color {
        switch mode {
        case .classic: return Color(red: 43/255, green: 174/255, blue: 170/255)
        case .darkVoid: return Color(red: 0.78, green: 0.80, blue: 0.84)
        case .aero: return Color(red: 30/255, green: 144/255, blue: 255/255)
        }
    }

    public static var accentYellow: Color {
        switch mode {
        case .classic: return Color(red: 255/255, green: 215/255, blue: 0/255)
        case .darkVoid: return Color.white
        case .aero: return Color(red: 0/255, green: 180/255, blue: 216/255)
        }
    }

    /// Tiny status/indicator points. Void gets a restrained neon tick.
    public static var indicator: Color {
        switch mode {
        case .classic: return Color(red: 255/255, green: 215/255, blue: 0/255)
        case .darkVoid: return Color(red: 0.35, green: 1.0, blue: 0.55)
        case .aero: return Color(red: 0.20, green: 0.80, blue: 0.78)
        }
    }

    public static var mint: Color {
        switch mode {
        case .aero: return Color(red: 72/255, green: 202/255, blue: 228/255)
        default: return Color(red: 43/255, green: 174/255, blue: 170/255)
        }
    }

    public static var textPrimary: Color {
        switch mode {
        case .aero: return Color(red: 0/255, green: 48/255, blue: 100/255)
        default: return Color.white
        }
    }

    public static var textSecondary: Color {
        switch mode {
        case .classic: return Color.bmoCream.opacity(0.72)
        case .darkVoid: return Color.white.opacity(0.55)
        case .aero: return Color(red: 0/255, green: 80/255, blue: 140/255).opacity(0.75)
        }
    }

    /// Aero-style glossy gradient background for cards and views
    public static var aeroGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 180/255, green: 225/255, blue: 255/255),
                Color(red: 210/255, green: 240/255, blue: 255/255),
                Color(red: 255/255, green: 255/255, blue: 255/255).opacity(0.9)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Top-down white-to-transparent gloss occupying the top 45% of a container —
    /// the Aero plexiglass sheen.
    public static var aeroShineGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: Color.white.opacity(0.55), location: 0.0),
                .init(color: Color.white.opacity(0.0), location: 0.45)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    /// Synchronized theme/layout transition profile.
    public static let themeTransition: Animation = .smooth(duration: 0.35)

    public static let radiusCard: CGFloat = 12
    public static let spaceSm: CGFloat = 4
    public static let spaceMd: CGFloat = 8
    public static let spaceLg: CGFloat = 16
    public static let bottomNavInset: CGFloat = 140
}

// MARK: - Theme-Aware Container ("the card system")

/// One container language per theme:
/// - Classic: opaque matte mint block, crisp blocky boundary.
/// - Dark Void: layered charcoal with a soft drop shadow.
/// - Aero: glossy plexiglass — ultraThinMaterial, top gloss, sharp white stroke.
struct BMOCardModifier: ViewModifier {
    @AppStorage("bmoTheme") private var themeRaw: String = "Classic BMO"
    var cornerRadius: CGFloat?

    func body(content: Content) -> some View {
        let mode = BMOThemeMode.from(themeRaw)
        let radius = cornerRadius ?? (mode == .classic ? 10 : 16)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)

        Group {
            switch mode {
            case .classic:
                content
                    .background(BMOTheme.cardSurface, in: shape)
                    .overlay(shape.strokeBorder(Color.black.opacity(0.45), lineWidth: 2))
            case .darkVoid:
                content
                    .background(Color(bmoHex: "#16161A"), in: shape)
                    .overlay(shape.strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
                    .shadow(color: .black.opacity(0.4), radius: 8, y: 4)
            case .aero:
                content
                    .background(.ultraThinMaterial, in: shape)
                    .overlay(
                        shape
                            .fill(BMOTheme.aeroShineGradient)
                            .allowsHitTesting(false)
                    )
                    .overlay(shape.strokeBorder(Color.white.opacity(0.65), lineWidth: 1.2))
            }
        }
        .animation(BMOTheme.themeTransition, value: themeRaw)
    }
}

extension View {
    /// Applies the active theme's container architecture. Adds no padding.
    func bmoCard(cornerRadius: CGFloat? = nil) -> some View {
        modifier(BMOCardModifier(cornerRadius: cornerRadius))
    }
}

// MARK: - Legacy surface name, now routed through the card system

extension View {
    func vaultGlassSurface(cornerRadius: CGFloat = 12) -> some View {
        bmoCard(cornerRadius: cornerRadius)
    }
}

// MARK: - Aero Animated Mesh Canvas

/// Fluid 3x3 mesh built from a mid-2000s vector palette (pool aqua, crisp lime,
/// bright sky blue, soft solar yellow) that morphs on a continuous 12s loop.
struct AeroMeshBackground: View {
    private static let poolAqua = Color(red: 0.20, green: 0.80, blue: 0.78)
    private static let crispLime = Color(red: 0.62, green: 0.89, blue: 0.30)
    private static let skyBlue = Color(red: 0.45, green: 0.78, blue: 0.98)
    private static let solarYellow = Color(red: 1.00, green: 0.88, blue: 0.45)
    private static let cloudWhite = Color(red: 0.93, green: 0.99, blue: 1.00)

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let phase = t.truncatingRemainder(dividingBy: 12.0) / 12.0 * 2.0 * .pi
            mesh(phase: phase)
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func mesh(phase: Double) -> some View {
        if #available(iOS 18.0, *) {
            let drift = Float(0.16 * sin(phase))
            let swell = Float(0.16 * cos(phase))
            MeshGradient(
                width: 3,
                height: 3,
                points: [
                    [0.0, 0.0], [0.5 + drift * 0.5, 0.0], [1.0, 0.0],
                    [0.0, 0.5 + swell * 0.5], [0.5 + drift, 0.5 + swell], [1.0, 0.5 - swell * 0.5],
                    [0.0, 1.0], [0.5 - drift * 0.5, 1.0], [1.0, 1.0]
                ],
                colors: [
                    Self.skyBlue, Self.poolAqua, Self.skyBlue,
                    Self.crispLime, Self.cloudWhite, Self.solarYellow,
                    Self.poolAqua, Self.skyBlue, Self.crispLime
                ]
            )
        } else {
            // iOS 17 fallback: the same palette on a slowly orbiting linear sweep.
            LinearGradient(
                colors: [Self.skyBlue, Self.poolAqua, Self.cloudWhite, Self.crispLime, Self.solarYellow],
                startPoint: UnitPoint(x: 0.5 + 0.5 * cos(phase), y: 0.5 + 0.5 * sin(phase)),
                endPoint: UnitPoint(x: 0.5 - 0.5 * cos(phase), y: 0.5 - 0.5 * sin(phase))
            )
        }
    }
}

// MARK: - Screen Background

struct BMOBackgroundModifier: ViewModifier {
    @AppStorage("bmoTheme") private var theme: String = "Classic BMO"

    func body(content: Content) -> some View {
        Group {
            if BMOThemeMode.from(theme) == .aero {
                content.background(AeroMeshBackground())
            } else {
                content.background(BMOTheme.bgDark.ignoresSafeArea())
            }
        }
        .animation(BMOTheme.themeTransition, value: theme)
    }
}

extension View {
    func bmoBackground() -> some View {
        self.modifier(BMOBackgroundModifier())
    }
}

struct DeformingBMOButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .offset(y: configuration.isPressed ? 5 : 0)
            .shadow(color: .black.opacity(0.38), radius: 0, y: configuration.isPressed ? 1 : 6)
            .animation(.spring(response: 0.22, dampingFraction: 0.55), value: configuration.isPressed)
            .modifier(DeformingFeedbackModifier(isPressed: configuration.isPressed))
    }
}

struct DeformingFeedbackModifier: ViewModifier {
    let isPressed: Bool

    func body(content: Content) -> some View {
        content.sensoryFeedback(.impact(flexibility: .soft, intensity: 0.75), trigger: isPressed)
    }
}
