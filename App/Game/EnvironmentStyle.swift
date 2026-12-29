import UIKit
import SpeedRushCore

struct PropRule {
    let model: String
    let weight: Double
    let height: ClosedRange<Double>   // target height in metres
    let offset: ClosedRange<Double>   // distance from road edge
    let spacing: Double
}

/// Look and feel of each region.
struct EnvironmentStyle {
    let id: EnvironmentID
    let skyTop: UIColor, skyHorizon: UIColor, skyBottom: UIColor
    let sunGlow: UIColor?
    let fogColor: UIColor
    let fogStart: CGFloat, fogEnd: CGFloat
    let sunColor: UIColor, sunIntensity: CGFloat, sunAngle: (Float, Float)
    let ambient: UIColor, ambientIntensity: CGFloat
    let envIntensity: CGFloat
    let roadTint: UIColor, roadWet: Bool, roadRoughness: CGFloat
    let lineColor: UIColor
    let groundBase: UIColor, groundSpeck: UIColor
    let far: UIColor, farHaze: UIColor, farJagged: CGFloat, skyline: Bool
    let props: [PropRule]
    let water: Bool          // ocean on the right (coast)
    let neon: Bool
    let streetLights: Bool
    let weather: Weather

    static func of(_ id: EnvironmentID) -> EnvironmentStyle {
        func c(_ r: Double, _ g: Double, _ b: Double) -> UIColor { UIColor(red: r, green: g, blue: b, alpha: 1) }
        switch id {
        case .coastal:
            return .init(id: id, skyTop: c(0.18, 0.42, 0.80), skyHorizon: c(0.98, 0.78, 0.55), skyBottom: c(0.95, 0.70, 0.50), sunGlow: c(1, 0.85, 0.5),
                         fogColor: c(0.95, 0.80, 0.65), fogStart: 120, fogEnd: 520,
                         sunColor: c(1.0, 0.90, 0.75), sunIntensity: 1500, sunAngle: (-0.75, 0.55), ambient: c(0.55, 0.65, 0.85), ambientIntensity: 420, envIntensity: 1.3,
                         roadTint: c(0.20, 0.20, 0.22), roadWet: false, roadRoughness: 0.75, lineColor: .white,
                         groundBase: c(0.86, 0.76, 0.55), groundSpeck: c(0.6, 0.5, 0.35),
                         far: c(0.45, 0.50, 0.62), farHaze: c(0.75, 0.70, 0.72), farJagged: 0.7, skyline: false,
                         props: [.init(model: "prop_palm_tall", weight: 3, height: 8...11, offset: 3...9, spacing: 14),
                                 .init(model: "prop_palm_bend", weight: 2, height: 7...10, offset: 3...12, spacing: 14),
                                 .init(model: "prop_bush", weight: 2, height: 1...1.8, offset: 2...10, spacing: 8),
                                 .init(model: "prop_rock_large", weight: 1, height: 1.2...2.5, offset: 6...20, spacing: 20)],
                         water: true, neon: false, streetLights: true, weather: .clear)
        case .downtown:
            return .init(id: id, skyTop: c(0.35, 0.55, 0.85), skyHorizon: c(0.80, 0.86, 0.92), skyBottom: c(0.7, 0.75, 0.8), sunGlow: c(1, 0.95, 0.85),
                         fogColor: c(0.76, 0.82, 0.90), fogStart: 110, fogEnd: 480,
                         sunColor: c(1.0, 0.97, 0.92), sunIntensity: 1400, sunAngle: (-0.9, -0.35), ambient: c(0.6, 0.66, 0.78), ambientIntensity: 480, envIntensity: 1.2,
                         roadTint: c(0.17, 0.17, 0.19), roadWet: false, roadRoughness: 0.7, lineColor: .white,
                         groundBase: c(0.55, 0.55, 0.57), groundSpeck: c(0.3, 0.3, 0.32),
                         far: c(0.45, 0.52, 0.62), farHaze: c(0.66, 0.72, 0.80), farJagged: 0.5, skyline: true,
                         props: [.init(model: "prop_sky_b", weight: 2, height: 40...70, offset: 10...22, spacing: 26),
                                 .init(model: "prop_sky_d", weight: 2, height: 50...85, offset: 12...26, spacing: 28),
                                 .init(model: "prop_sky_c", weight: 2, height: 35...60, offset: 10...24, spacing: 26),
                                 .init(model: "prop_bld_l", weight: 2, height: 18...30, offset: 6...14, spacing: 18),
                                 .init(model: "prop_bld_j", weight: 1, height: 14...22, offset: 6...14, spacing: 22),
                                 .init(model: "prop_tree_oak", weight: 1, height: 5...7, offset: 2...4, spacing: 12)],
                         water: false, neon: false, streetLights: true, weather: .haze)
        case .desert:
            return .init(id: id, skyTop: c(0.30, 0.55, 0.88), skyHorizon: c(0.98, 0.86, 0.66), skyBottom: c(0.95, 0.78, 0.55), sunGlow: c(1, 0.95, 0.7),
                         fogColor: c(0.96, 0.84, 0.66), fogStart: 140, fogEnd: 600,
                         sunColor: c(1.0, 0.92, 0.78), sunIntensity: 1800, sunAngle: (-1.0, 0.4), ambient: c(0.75, 0.62, 0.50), ambientIntensity: 420, envIntensity: 1.2,
                         roadTint: c(0.24, 0.22, 0.21), roadWet: false, roadRoughness: 0.8, lineColor: c(1, 0.86, 0.3),
                         groundBase: c(0.88, 0.66, 0.42), groundSpeck: c(0.65, 0.42, 0.25),
                         far: c(0.70, 0.45, 0.32), farHaze: c(0.88, 0.68, 0.55), farJagged: 0.35, skyline: false,
                         props: [.init(model: "prop_cactus_tall", weight: 3, height: 3...5.5, offset: 3...16, spacing: 12),
                                 .init(model: "prop_cactus_short", weight: 2, height: 1.5...2.5, offset: 2...14, spacing: 10),
                                 .init(model: "prop_rock_tall", weight: 2, height: 6...14, offset: 10...30, spacing: 24),
                                 .init(model: "prop_cliff", weight: 1, height: 12...22, offset: 18...40, spacing: 40),
                                 .init(model: "prop_rock_tall2", weight: 1, height: 2...4, offset: 4...12, spacing: 16)],
                         water: false, neon: false, streetLights: false, weather: .dust)
        case .mountain:
            return .init(id: id, skyTop: c(0.32, 0.52, 0.78), skyHorizon: c(0.78, 0.85, 0.90), skyBottom: c(0.65, 0.72, 0.75), sunGlow: nil,
                         fogColor: c(0.72, 0.80, 0.86), fogStart: 60, fogEnd: 360,
                         sunColor: c(1.0, 0.96, 0.90), sunIntensity: 1200, sunAngle: (-0.8, -0.6), ambient: c(0.55, 0.65, 0.75), ambientIntensity: 520, envIntensity: 1.1,
                         roadTint: c(0.19, 0.19, 0.20), roadWet: false, roadRoughness: 0.72, lineColor: .white,
                         groundBase: c(0.30, 0.44, 0.24), groundSpeck: c(0.15, 0.25, 0.12),
                         far: c(0.40, 0.48, 0.58), farHaze: c(0.85, 0.90, 0.95), farJagged: 1.2, skyline: false,
                         props: [.init(model: "prop_pine_a", weight: 3, height: 9...15, offset: 3...18, spacing: 8),
                                 .init(model: "prop_pine_b", weight: 3, height: 10...16, offset: 4...22, spacing: 8),
                                 .init(model: "prop_pine_round", weight: 2, height: 6...9, offset: 3...14, spacing: 9),
                                 .init(model: "prop_cliff", weight: 1, height: 14...26, offset: 16...36, spacing: 30),
                                 .init(model: "prop_rock_tall", weight: 1, height: 3...6, offset: 3...10, spacing: 18)],
                         water: false, neon: false, streetLights: false, weather: .mist)
        case .neon:
            return .init(id: id, skyTop: c(0.03, 0.02, 0.10), skyHorizon: c(0.45, 0.08, 0.45), skyBottom: c(0.10, 0.03, 0.15), sunGlow: c(1.0, 0.2, 0.7),
                         fogColor: c(0.20, 0.05, 0.25), fogStart: 70, fogEnd: 380,
                         sunColor: c(0.55, 0.45, 1.0), sunIntensity: 380, sunAngle: (-0.9, 0.3), ambient: c(0.35, 0.25, 0.55), ambientIntensity: 300, envIntensity: 0.9,
                         roadTint: c(0.07, 0.07, 0.09), roadWet: true, roadRoughness: 0.22, lineColor: c(0.5, 0.95, 1.0),
                         groundBase: c(0.08, 0.07, 0.11), groundSpeck: c(0.3, 0.2, 0.4),
                         far: c(0.10, 0.04, 0.18), farHaze: c(0.30, 0.08, 0.35), farJagged: 0.5, skyline: true,
                         props: [.init(model: "neon_tower", weight: 4, height: 40...90, offset: 10...26, spacing: 24),
                                 .init(model: "neon_block", weight: 2, height: 14...26, offset: 5...12, spacing: 18)],
                         water: false, neon: true, streetLights: true, weather: .rain)
        }
    }
}
