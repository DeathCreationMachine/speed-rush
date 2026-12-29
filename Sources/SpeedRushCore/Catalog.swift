import Foundation

public enum CarTier: String, Codable, CaseIterable, Sendable {
    case starter, sports, supercar, hypercar, limited
    public var sortIndex: Int { CarTier.allCases.firstIndex(of: self) ?? 0 }
}

public enum Unlock: Codable, Equatable, Sendable {
    case free
    case coins(Int, minLevel: Int)
    case gems(Int)
    /// Earned by gameplay (e.g. weekly challenge) or included in a bundle; also buyable with gems.
    case limited(gems: Int, bundle: String)
}

/// Performance stats are normalised 0...1. Balance rule: paid / limited cars never exceed the best
/// coin-unlockable car on any stat by more than 0.03, and score formulas ignore the car entirely.
public struct CarStats: Codable, Equatable, Sendable {
    public var acceleration: Double
    public var topSpeed: Double
    public var handling: Double
    public var nitro: Double
    public var average: Double { (acceleration + topSpeed + handling + nitro) / 4 }
}

public struct CarSpec: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let tier: CarTier
    public let model: String
    public let stats: CarStats
    public let unlock: Unlock
    public let defaultPaint: String
    public let stockSpoiler: String
    public let tagline: String
}

public enum CosmeticKind: String, Codable, CaseIterable, Sendable {
    case paint, wheels, underglow, decal, spoiler, nitroFlame, trail
}

public enum CosmeticRarity: String, Codable, Sendable { case free, basic, premium, legendary }

public struct Cosmetic: Identifiable, Equatable, Sendable {
    public let id: String
    public let kind: CosmeticKind
    public let name: String
    public let rarity: CosmeticRarity
    /// RGB 0...1 (paint / glow / flame colour); secondary used for chameleon or two-tone.
    public let color: [Double]
    public let color2: [Double]?
    public let coinPrice: Int?
    public let gemPrice: Int?
    /// Some legendary items only come in a pack or bundle.
    public let packOnly: String?
}

public enum Catalog {
    public static let cars: [CarSpec] = [
        CarSpec(id: "pico", name: "Pico S", tier: .starter, model: "car_pico",
                stats: .init(acceleration: 0.42, topSpeed: 0.36, handling: 0.58, nitro: 0.40), unlock: .free,
                defaultPaint: "paint_sun", stockSpoiler: "spoiler_duck", tagline: "Light, nimble, eager"),
        CarSpec(id: "vela", name: "Vela GT", tier: .starter, model: "car_vela",
                stats: .init(acceleration: 0.48, topSpeed: 0.46, handling: 0.50, nitro: 0.44), unlock: .coins(2500, minLevel: 1),
                defaultPaint: "paint_cobalt", stockSpoiler: "spoiler_duck", tagline: "The grand tourer"),
        CarSpec(id: "bolt", name: "Bolt R", tier: .starter, model: "car_bolt",
                stats: .init(acceleration: 0.56, topSpeed: 0.48, handling: 0.56, nitro: 0.46), unlock: .coins(6000, minLevel: 3),
                defaultPaint: "paint_lime", stockSpoiler: "spoiler_wing", tagline: "Pocket rocket"),
        CarSpec(id: "strix", name: "Strix", tier: .sports, model: "car_strix",
                stats: .init(acceleration: 0.60, topSpeed: 0.58, handling: 0.60, nitro: 0.52), unlock: .coins(12000, minLevel: 5),
                defaultPaint: "paint_red", stockSpoiler: "spoiler_duck", tagline: "Sharp and hungry"),
        CarSpec(id: "kestrel", name: "Kestrel GT", tier: .sports, model: "car_kestrel",
                stats: .init(acceleration: 0.70, topSpeed: 0.62, handling: 0.50, nitro: 0.58), unlock: .coins(20000, minLevel: 7),
                defaultPaint: "paint_onyx", stockSpoiler: "spoiler_duck", tagline: "Long-hood muscle"),
        CarSpec(id: "torque", name: "Torque RS", tier: .sports, model: "car_torque",
                stats: .init(acceleration: 0.64, topSpeed: 0.64, handling: 0.66, nitro: 0.56), unlock: .coins(30000, minLevel: 9),
                defaultPaint: "paint_pearl", stockSpoiler: "spoiler_wing", tagline: "Track-bred"),
        CarSpec(id: "vortex", name: "Vortex", tier: .supercar, model: "car_vortex",
                stats: .init(acceleration: 0.74, topSpeed: 0.74, handling: 0.68, nitro: 0.66), unlock: .coins(55000, minLevel: 12),
                defaultPaint: "paint_blaze", stockSpoiler: "spoiler_wing", tagline: "Pure fury"),
        CarSpec(id: "halcyon", name: "Halcyon", tier: .supercar, model: "car_halcyon",
                stats: .init(acceleration: 0.70, topSpeed: 0.78, handling: 0.72, nitro: 0.62), unlock: .coins(75000, minLevel: 15),
                defaultPaint: "paint_ice", stockSpoiler: "spoiler_none", tagline: "Silent speed"),
        CarSpec(id: "mirage", name: "Mirage", tier: .supercar, model: "car_mirage",
                stats: .init(acceleration: 0.78, topSpeed: 0.76, handling: 0.70, nitro: 0.70), unlock: .coins(95000, minLevel: 18),
                defaultPaint: "paint_violet", stockSpoiler: "spoiler_duck", tagline: "Now you see it"),
        CarSpec(id: "zenith", name: "Zenith X", tier: .hypercar, model: "car_zenith",
                stats: .init(acceleration: 0.84, topSpeed: 0.86, handling: 0.74, nitro: 0.76), unlock: .coins(150000, minLevel: 22),
                defaultPaint: "paint_cyan", stockSpoiler: "spoiler_wing", tagline: "Peak engineering"),
        CarSpec(id: "apex", name: "Apex One", tier: .hypercar, model: "car_apex",
                stats: .init(acceleration: 0.86, topSpeed: 0.84, handling: 0.76, nitro: 0.74), unlock: .gems(900),
                defaultPaint: "paint_pearl", stockSpoiler: "spoiler_wing", tagline: "Cab-forward legend"),
        CarSpec(id: "phantom", name: "Neon Phantom", tier: .limited, model: "car_phantom",
                stats: .init(acceleration: 0.82, topSpeed: 0.86, handling: 0.76, nitro: 0.78), unlock: .limited(gems: 1200, bundle: "garage"),
                defaultPaint: "paint_onyx", stockSpoiler: "spoiler_duck", tagline: "Glows in the dark"),
        CarSpec(id: "flare", name: "Solar Flare", tier: .limited, model: "car_flare",
                stats: .init(acceleration: 0.86, topSpeed: 0.85, handling: 0.76, nitro: 0.79), unlock: .limited(gems: 1500, bundle: "legendary"),
                defaultPaint: "paint_gold", stockSpoiler: "spoiler_wing", tagline: "Burns brighter")
    ]

    public static func car(_ id: String) -> CarSpec { cars.first { $0.id == id } ?? cars[0] }

    public static let cosmetics: [Cosmetic] = {
        func c(_ id: String, _ k: CosmeticKind, _ n: String, _ r: CosmeticRarity, _ col: [Double], _ col2: [Double]? = nil, coins: Int? = nil, gems: Int? = nil, pack: String? = nil) -> Cosmetic {
            Cosmetic(id: id, kind: k, name: n, rarity: r, color: col, color2: col2, coinPrice: coins, gemPrice: gems, packOnly: pack)
        }
        return [
            // Paints (each car's default paint is free for that car; others are global unlocks)
            c("paint_sun", .paint, "Sunburst Yellow", .free, [0.98, 0.76, 0.06]),
            c("paint_cobalt", .paint, "Cobalt Blue", .free, [0.08, 0.32, 0.86]),
            c("paint_lime", .paint, "Acid Lime", .free, [0.45, 0.86, 0.12]),
            c("paint_red", .paint, "Rosso Red", .free, [0.86, 0.06, 0.08]),
            c("paint_onyx", .paint, "Onyx Black", .free, [0.04, 0.04, 0.05]),
            c("paint_pearl", .paint, "Pearl White", .free, [0.93, 0.93, 0.95]),
            c("paint_blaze", .paint, "Blaze Orange", .basic, [0.96, 0.36, 0.02], coins: 1500),
            c("paint_ice", .paint, "Glacier Ice", .basic, [0.58, 0.78, 0.92], coins: 1500),
            c("paint_violet", .paint, "Ultra Violet", .basic, [0.52, 0.10, 0.76], coins: 1500),
            c("paint_cyan", .paint, "Electric Cyan", .basic, [0.02, 0.62, 0.86], coins: 2000),
            c("paint_racing_green", .paint, "Racing Green", .basic, [0.03, 0.28, 0.16], coins: 2000),
            c("paint_rose", .paint, "Rose Gold", .premium, [0.86, 0.55, 0.48], gems: 120),
            c("paint_gold", .paint, "Liquid Gold", .premium, [0.95, 0.70, 0.18], gems: 180),
            c("paint_midnight", .paint, "Midnight Chrome", .premium, [0.10, 0.12, 0.22], gems: 180),
            c("paint_chameleon", .paint, "Chameleon Shift", .legendary, [0.10, 0.75, 0.55], [0.50, 0.10, 0.80], gems: 400),
            c("paint_aurora", .paint, "Aurora Flux", .legendary, [0.05, 0.85, 0.75], [0.85, 0.15, 0.65], pack: "pack_aurora"),
            // Wheels (rim finishes)
            c("wheels_silver", .wheels, "Forged Silver", .free, [0.62, 0.63, 0.66]),
            c("wheels_black", .wheels, "Stealth Black", .basic, [0.05, 0.05, 0.06], coins: 1200),
            c("wheels_bronze", .wheels, "Bronze Mesh", .basic, [0.55, 0.36, 0.16], coins: 1800),
            c("wheels_chrome", .wheels, "Mirror Chrome", .premium, [0.92, 0.92, 0.95], gems: 100, pack: nil),
            c("wheels_gold", .wheels, "24K Gold", .legendary, [0.95, 0.72, 0.2], gems: 300),
            // Underglow
            c("glow_none", .underglow, "No Underglow", .free, [0, 0, 0]),
            c("glow_cyan", .underglow, "Cyan Glow", .basic, [0.0, 0.9, 1.0], coins: 3000),
            c("glow_magenta", .underglow, "Magenta Glow", .basic, [1.0, 0.1, 0.8], coins: 3000),
            c("glow_lime", .underglow, "Toxic Glow", .premium, [0.5, 1.0, 0.1], gems: 90, pack: nil),
            c("glow_neon", .underglow, "Neon Pulse", .premium, [0.3, 0.4, 1.0], [1.0, 0.1, 0.6], pack: "pack_neon"),
            // Decals
            c("decal_none", .decal, "Clean", .free, [0, 0, 0]),
            c("decal_stripes", .decal, "Twin Stripes", .basic, [0.95, 0.95, 0.97], coins: 2500),
            c("decal_center", .decal, "Center Stripe", .basic, [0.05, 0.05, 0.06], coins: 2500),
            c("decal_flash", .decal, "Side Flash", .premium, [1.0, 0.75, 0.1], gems: 120),
            c("decal_carbon", .decal, "Carbon Hood", .premium, [0.06, 0.06, 0.07], gems: 150),
            // Spoilers
            c("spoiler_none", .spoiler, "No Spoiler", .free, [0, 0, 0]),
            c("spoiler_duck", .spoiler, "Ducktail", .free, [0, 0, 0]),
            c("spoiler_wing", .spoiler, "GT Wing", .basic, [0, 0, 0], coins: 4000),
            c("spoiler_swan", .spoiler, "Swan Neck", .premium, [0, 0, 0], gems: 150),
            // Nitro flames
            c("flame_blue", .nitroFlame, "Blue Flame", .free, [0.25, 0.55, 1.0]),
            c("flame_purple", .nitroFlame, "Plasma Purple", .basic, [0.7, 0.2, 1.0], coins: 5000),
            c("flame_green", .nitroFlame, "Venom Green", .premium, [0.3, 1.0, 0.3], gems: 120),
            c("flame_gold", .nitroFlame, "Solar Gold", .legendary, [1.0, 0.75, 0.15], pack: "legendary"),
            c("flame_chrome", .nitroFlame, "Chrome Fire", .premium, [0.85, 0.9, 1.0], pack: "pack_chrome"),
            // Trails
            c("trail_none", .trail, "Standard Tail Lights", .free, [1.0, 0.1, 0.1]),
            c("trail_cyan", .trail, "Light Streak", .basic, [0.1, 0.9, 1.0], coins: 6000),
            c("trail_magenta", .trail, "Neon Ribbon", .premium, [1.0, 0.15, 0.75], gems: 160),
            c("trail_aurora", .trail, "Aurora Trail", .legendary, [0.1, 1.0, 0.7], [0.9, 0.2, 0.9], pack: "pack_aurora"),
            c("trail_chrome", .trail, "Chrome Streak", .premium, [0.9, 0.95, 1.0], pack: "pack_chrome")
        ]
    }()

    public static func cosmetic(_ id: String) -> Cosmetic? { cosmetics.first { $0.id == id } }
    public static func cosmetics(of kind: CosmeticKind) -> [Cosmetic] { cosmetics.filter { $0.kind == kind } }

    /// Default loadout every player owns.
    public static let defaultOwnedCosmetics: Set<String> = Set(cosmetics.filter { $0.rarity == .free }.map(\.id))
}
