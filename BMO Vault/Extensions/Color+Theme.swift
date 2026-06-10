import Foundation
import SwiftUI

extension Color {
    static let bmoBody = Color(red: 0.08, green: 0.66, blue: 0.58)
    static let bmoDeepBackground = Color(red: 0.04, green: 0.16, blue: 0.15)
    static let bmoPanel = Color(red: 0.06, green: 0.31, blue: 0.29)
    static let bmoMutedTeal = Color(red: 0.15, green: 0.50, blue: 0.47)
    static let bmoScreen = Color(red: 0.73, green: 0.93, blue: 0.80)
    static let bmoScreenInk = Color(red: 0.02, green: 0.08, blue: 0.07)
    static let bmoScreenGlow = Color(red: 0.52, green: 1.00, blue: 0.72)
    static let bmoCream = Color(red: 0.92, green: 0.96, blue: 0.88)
    static let bmoYellow = Color(red: 0.96, green: 0.82, blue: 0.24)
    static let bmoActionBlue = Color(red: 0.08, green: 0.48, blue: 0.86)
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

public enum BMOTheme {
    private static var isDarkVoid: Bool {
        UserDefaults.standard.string(forKey: "bmoTheme") == "Dark Void"
    }
    private static var isAero: Bool {
        UserDefaults.standard.string(forKey: "bmoTheme") == "BMO Aero"
    }

    public static var bgDark: Color {
        if isDarkVoid { return Color(red: 10/255, green: 10/255, blue: 12/255) }
        if isAero { return Color(red: 220/255, green: 240/255, blue: 255/255) }
        return Color(red: 26/255, green: 26/255, blue: 29/255)
    }
    public static var surfaceTeal: Color {
        if isDarkVoid { return Color(red: 25/255, green: 25/255, blue: 28/255) }
        if isAero { return Color(red: 30/255, green: 144/255, blue: 255/255) }
        return Color(red: 43/255, green: 174/255, blue: 170/255)
    }
    public static var accentYellow: Color {
        if isDarkVoid { return Color.white }
        if isAero { return Color(red: 0/255, green: 180/255, blue: 216/255) }
        return Color(red: 255/255, green: 215/255, blue: 0/255)
    }
    public static var mint: Color {
        if isAero { return Color(red: 72/255, green: 202/255, blue: 228/255) }
        return Color(red: 43/255, green: 174/255, blue: 170/255)
    }
    public static var textPrimary: Color {
        if isAero { return Color(red: 0/255, green: 48/255, blue: 100/255) }
        return Color.white
    }
    public static var textSecondary: Color {
        if isDarkVoid { return Color.white.opacity(0.5) }
        if isAero { return Color(red: 0/255, green: 80/255, blue: 140/255).opacity(0.75) }
        return Color.bmoCream.opacity(0.72)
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
    
    /// Aero-style glossy card overlay for the "glass shine" look
    public static var aeroShineGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(0.55),
                Color.white.opacity(0.0)
            ],
            startPoint: .top,
            endPoint: .center
        )
    }
    
    public static let radiusCard: CGFloat = 12
    public static let spaceSm: CGFloat = 4
    public static let spaceMd: CGFloat = 8
    public static let spaceLg: CGFloat = 16
    public static let bottomNavInset: CGFloat = 140
}

import SwiftUI

struct VaultGlassSurface<Content: View>: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let cornerRadius: CGFloat
    @ViewBuilder var content: Content
    
    var body: some View {
        if #available(iOS 17.0, *), !reduceTransparency {
            content
                .background(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.bmoScreenGlow.opacity(0.15), lineWidth: 1)
                )
        } else {
            content
                .background(Color.bmoPanel, in: RoundedRectangle(cornerRadius: cornerRadius))
        }
    }
}

extension View {
    func vaultGlassSurface(cornerRadius: CGFloat = 12) -> some View {
        VaultGlassSurface(cornerRadius: cornerRadius) { self }
    }
}

struct BMOBackgroundModifier: ViewModifier {
    @AppStorage("bmoTheme") private var theme: String = "BMO Green"
    
    func body(content: Content) -> some View {
        if theme == "BMO Aero" {
            content.background(
                ZStack {
                    // Sky blue to deep aqua gradient
                    LinearGradient(
                        colors: [
                            Color(red: 0.6, green: 0.85, blue: 0.95),
                            Color(red: 0.3, green: 0.7, blue: 0.9),
                            Color(red: 0.1, green: 0.5, blue: 0.8)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ).ignoresSafeArea()
                    
                    // Subtle light rays or glare
                    LinearGradient(
                        colors: [Color.white.opacity(0.3), Color.clear, Color.clear],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ).ignoresSafeArea()
                }
            )
        } else {
            content.background(BMOTheme.bgDark.ignoresSafeArea())
        }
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
        if #available(iOS 17.0, *) {
            content.sensoryFeedback(.impact(flexibility: .soft, intensity: 0.75), trigger: isPressed)
        } else {
            content
        }
    }
}
