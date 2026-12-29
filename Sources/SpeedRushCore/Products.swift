import Foundation

/// App Store product identifiers (configurable in one place) and what each grants.
public enum ProductKind: String, Sendable { case consumable, nonConsumable }

public struct ProductInfo: Identifiable, Sendable {
    public let id: String
    public let kind: ProductKind
    public let titleKey: String
    public let fallbackTitle: String
    public let usdPrice: String       // reference tier only; UI always shows StoreKit's localized price
    public let gems: Int
    public let coins: Int
    public let cars: [String]
    public let cosmetics: [String]
    public let removesAds: Bool
}

public enum Products {
    public static let prefix = "com.khalidsaif.speedrush."
    public static let removeAds = prefix + "removeads"
    public static let gems100 = prefix + "gems100"
    public static let gems550 = prefix + "gems550"
    public static let gems1200 = prefix + "gems1200"
    public static let gems2500 = prefix + "gems2500"
    public static let bundleStarter = prefix + "bundle.starter"
    public static let bundleSports = prefix + "bundle.sports"
    public static let bundleGarage = prefix + "bundle.garage"
    public static let bundleLegendary = prefix + "bundle.legendary"
    public static let packNeon = prefix + "pack.neon"
    public static let packChrome = prefix + "pack.chrome"
    public static let packAurora = prefix + "pack.aurora"

    public static let all: [ProductInfo] = [
        .init(id: removeAds, kind: .nonConsumable, titleKey: "iap.removeads", fallbackTitle: "Remove Ads", usdPrice: "4.99", gems: 0, coins: 0, cars: [], cosmetics: [], removesAds: true),
        .init(id: gems100, kind: .consumable, titleKey: "iap.gems100", fallbackTitle: "100 Rush Gems", usdPrice: "0.99", gems: 100, coins: 0, cars: [], cosmetics: [], removesAds: false),
        .init(id: gems550, kind: .consumable, titleKey: "iap.gems550", fallbackTitle: "550 Rush Gems", usdPrice: "3.99", gems: 550, coins: 0, cars: [], cosmetics: [], removesAds: false),
        .init(id: gems1200, kind: .consumable, titleKey: "iap.gems1200", fallbackTitle: "1,200 Rush Gems", usdPrice: "7.99", gems: 1200, coins: 0, cars: [], cosmetics: [], removesAds: false),
        .init(id: gems2500, kind: .consumable, titleKey: "iap.gems2500", fallbackTitle: "2,500 Rush Gems", usdPrice: "14.99", gems: 2500, coins: 0, cars: [], cosmetics: [], removesAds: false),
        .init(id: bundleStarter, kind: .nonConsumable, titleKey: "iap.bundle.starter", fallbackTitle: "Starter Bundle", usdPrice: "1.99", gems: 150, coins: 5000, cars: ["bolt"], cosmetics: ["glow_cyan"], removesAds: false),
        .init(id: bundleSports, kind: .nonConsumable, titleKey: "iap.bundle.sports", fallbackTitle: "Sports Bundle", usdPrice: "3.99", gems: 300, coins: 10000, cars: ["torque"], cosmetics: ["paint_rose", "spoiler_wing", "decal_stripes"], removesAds: false),
        .init(id: bundleGarage, kind: .nonConsumable, titleKey: "iap.bundle.garage", fallbackTitle: "Premium Garage Bundle", usdPrice: "7.99", gems: 600, coins: 20000, cars: ["mirage", "phantom"], cosmetics: ["glow_magenta", "wheels_chrome", "decal_flash"], removesAds: false),
        .init(id: bundleLegendary, kind: .nonConsumable, titleKey: "iap.bundle.legendary", fallbackTitle: "Legendary Car Bundle", usdPrice: "9.99", gems: 800, coins: 0, cars: ["flare"], cosmetics: ["flame_gold", "wheels_gold", "paint_gold"], removesAds: false),
        .init(id: packNeon, kind: .nonConsumable, titleKey: "iap.pack.neon", fallbackTitle: "Neon Pulse Pack", usdPrice: "0.99", gems: 0, coins: 0, cars: [], cosmetics: ["glow_neon", "trail_cyan"], removesAds: false),
        .init(id: packChrome, kind: .nonConsumable, titleKey: "iap.pack.chrome", fallbackTitle: "Chrome Fire Pack", usdPrice: "1.99", gems: 0, coins: 0, cars: [], cosmetics: ["flame_chrome", "trail_chrome", "wheels_chrome"], removesAds: false),
        .init(id: packAurora, kind: .nonConsumable, titleKey: "iap.pack.aurora", fallbackTitle: "Aurora Legend Pack", usdPrice: "3.99", gems: 0, coins: 0, cars: [], cosmetics: ["paint_aurora", "trail_aurora", "glow_neon"], removesAds: false)
    ]

    public static func info(_ id: String) -> ProductInfo? { all.first { $0.id == id } }
    public static var identifiers: [String] { all.map(\.id) }
    public static func bundleID(forTag tag: String) -> String? {
        switch tag {
        case "garage": return bundleGarage
        case "legendary": return bundleLegendary
        case "pack_neon": return packNeon
        case "pack_chrome": return packChrome
        case "pack_aurora": return packAurora
        default: return nil
        }
    }
}
