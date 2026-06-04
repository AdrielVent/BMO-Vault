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
    public static let bgDark = Color(red: 26/255, green: 26/255, blue: 29/255)
    public static let surfaceTeal = Color(red: 43/255, green: 174/255, blue: 170/255)
    public static let accentYellow = Color(red: 255/255, green: 215/255, blue: 0/255)
    public static let textPrimary = Color.white
    public static let textSecondary = Color.gray
    
    public static let radiusCard: CGFloat = 12
    public static let spaceSm: CGFloat = 4
    public static let spaceMd: CGFloat = 8
    public static let spaceLg: CGFloat = 16
}
