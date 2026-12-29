import SwiftUI
import SpeedRushCore

/// Speed Rush look: graphite night, one hot "rush" orange-red, cyan for gems and nitro.
enum Theme {
    static let ink = Color(red: 0.035, green: 0.043, blue: 0.063)        // #090B10
    static let panel = Color(red: 0.075, green: 0.086, blue: 0.118)      // #13161E
    static let panelHi = Color(red: 0.115, green: 0.130, blue: 0.175)
    static let line = Color.white.opacity(0.09)
    static let rush = Color(red: 1.0, green: 0.30, blue: 0.10)           // #FF4D1A
    static let rushDeep = Color(red: 0.86, green: 0.16, blue: 0.06)
    static let gold = Color(red: 1.0, green: 0.78, blue: 0.20)
    static let gem = Color(red: 0.25, green: 0.88, blue: 1.0)
    static let good = Color(red: 0.30, green: 0.90, blue: 0.50)
    static let text = Color.white
    static let sub = Color.white.opacity(0.62)
    static let radius: CGFloat = 14

    static func display(_ size: CGFloat, italic: Bool = true) -> Font {
        Lang.isArabic ? .custom("Cairo-Black", size: size * 0.92) : .custom(italic ? "ChakraPetch-BoldItalic" : "ChakraPetch-Bold", size: size)
    }
    static func title(_ size: CGFloat) -> Font {
        Lang.isArabic ? .custom("Cairo-ExtraBold", size: size * 0.95) : .custom("ChakraPetch-Bold", size: size)
    }
    static func body(_ size: CGFloat) -> Font {
        Lang.isArabic ? .custom("Cairo-SemiBold", size: size) : .custom("ChakraPetch-SemiBold", size: size)
    }
    /// Numbers always use the racing face so digits line up.
    static func digits(_ size: CGFloat) -> Font { .custom("ChakraPetch-BoldItalic", size: size).monospacedDigit() }

    static let rushGradient = LinearGradient(colors: [Color(red: 1.0, green: 0.45, blue: 0.12), rushDeep], startPoint: .top, endPoint: .bottom)
    static let backdrop = LinearGradient(colors: [Color(red: 0.07, green: 0.08, blue: 0.12), ink], startPoint: .top, endPoint: .bottom)

    static func tierColor(_ tier: CarTier) -> Color {
        switch tier {
        case .starter: return Color(red: 0.55, green: 0.75, blue: 0.95)
        case .sports: return Color(red: 0.35, green: 0.9, blue: 0.5)
        case .supercar: return Color(red: 1.0, green: 0.55, blue: 0.15)
        case .hypercar: return Color(red: 0.95, green: 0.25, blue: 0.45)
        case .limited: return gold
        }
    }
}


extension CarTier {
    var label: String {
        switch self {
        case .starter: return L("tier.starter", "Starter")
        case .sports: return L("tier.sports", "Sports")
        case .supercar: return L("tier.supercar", "Supercar")
        case .hypercar: return L("tier.hypercar", "Hypercar")
        case .limited: return L("tier.limited", "Limited Edition")
        }
    }
}

/// Spring-press button style with haptic + click.
struct PressStyle: ButtonStyle {
    var scale: CGFloat = 0.94
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .brightness(configuration.isPressed ? -0.06 : 0)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

extension View {
    func panel(_ radius: CGFloat = Theme.radius) -> some View {
        background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Theme.line, lineWidth: 1))
    }
}
