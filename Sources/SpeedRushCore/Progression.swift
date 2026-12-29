import Foundation

public enum MissionType: String, Codable, CaseIterable, Sendable {
    case driveTotal, driveSingleRun, collectCoins, nearMisses, overtakes, useNitro, reachSpeed, scoreSingleRun, playRuns, comboX
}

public struct Mission: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var type: MissionType
    public var target: Int
    public var progress: Int
    public var rewardCoins: Int
    public var rewardGems: Int
    public var claimed: Bool
    public var isComplete: Bool { progress >= target }
}

public struct DayKey {
    public static func key(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    public static func weekKey(_ date: Date, calendar: Calendar = .current) -> String {
        var cal = calendar; cal.firstWeekday = 2
        let c = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return String(format: "%04d-W%02d", c.yearForWeekOfYear ?? 0, c.weekOfYear ?? 0)
    }
    public static func daysBetween(_ a: String, _ b: String) -> Int? {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "UTC"); f.locale = Locale(identifier: "en_US_POSIX")
        guard let da = f.date(from: a), let db = f.date(from: b) else { return nil }
        return Int((db.timeIntervalSince(da) / 86400).rounded())
    }
}

public enum MissionFactory {
    static let dailyPool: [(MissionType, [Int], Int)] = [
        (.driveTotal, [2000, 3500, 5000], 150),
        (.driveSingleRun, [1000, 1800, 2600], 200),
        (.collectCoins, [60, 100, 160], 150),
        (.nearMisses, [6, 10, 16], 180),
        (.overtakes, [20, 35, 55], 150),
        (.useNitro, [3, 5, 8], 150),
        (.reachSpeed, [180, 210, 240], 200),
        (.scoreSingleRun, [2500, 5000, 9000], 220),
        (.playRuns, [3, 5, 8], 120),
        (.comboX, [3, 5, 8], 220)
    ]

    public static func daily(dayKey: String, level: Int) -> [Mission] {
        var rng = SeededRNG(seed: ("daily" + dayKey).stableHash)
        var pool = dailyPool
        pool.shuffle(using: &rng)
        let tier = level < 6 ? 0 : (level < 15 ? 1 : 2)
        return pool.prefix(3).enumerated().map { i, item in
            let target = item.1[tier]
            return Mission(id: "d-\(dayKey)-\(i)", type: item.0, target: target, progress: 0,
                           rewardCoins: item.2 * (tier + 2), rewardGems: i == 2 ? 5 : 0, claimed: false)
        }
    }

    public static func weekly(weekKey: String) -> [Mission] {
        var rng = SeededRNG(seed: ("weekly" + weekKey).stableHash)
        let options: [(MissionType, Int, Int, Int)] = [
            (.driveTotal, 30000, 2500, 15), (.nearMisses, 120, 2500, 15), (.collectCoins, 1200, 2000, 15),
            (.overtakes, 500, 2000, 15), (.comboX, 10, 3000, 20), (.useNitro, 40, 2000, 15), (.driveSingleRun, 5000, 3000, 20)
        ]
        var o = options; o.shuffle(using: &rng)
        return o.prefix(3).enumerated().map { i, m in
            Mission(id: "w-\(weekKey)-\(i)", type: m.0, target: m.1, progress: 0, rewardCoins: m.2, rewardGems: m.3, claimed: false)
        }
    }

    /// Applies a finished run to mission progress.
    public static func apply(_ run: RunStats, to missions: inout [Mission]) {
        for i in missions.indices where !missions[i].claimed {
            var m = missions[i]
            switch m.type {
            case .driveTotal: m.progress += Int(run.distance)
            case .driveSingleRun: m.progress = max(m.progress, Int(run.distance))
            case .collectCoins: m.progress += run.coins
            case .nearMisses: m.progress += run.nearMisses
            case .overtakes: m.progress += run.overtakes
            case .useNitro: m.progress += run.nitroUses
            case .reachSpeed: m.progress = max(m.progress, run.topSpeedKmh)
            case .scoreSingleRun: m.progress = max(m.progress, run.score)
            case .playRuns: m.progress += 1
            case .comboX: m.progress = max(m.progress, run.bestCombo)
            }
            m.progress = min(m.progress, m.target)
            missions[i] = m
        }
    }
}

public struct DailyRewardDay: Sendable, Equatable {
    public let coins: Int
    public let gems: Int
}

public enum DailyRewards {
    public static let ladder: [DailyRewardDay] = [
        .init(coins: 200, gems: 0), .init(coins: 300, gems: 0), .init(coins: 0, gems: 10), .init(coins: 500, gems: 0),
        .init(coins: 750, gems: 0), .init(coins: 0, gems: 20), .init(coins: 1500, gems: 30)
    ]
}

public struct Achievement: Identifiable, Sendable {
    public let id: String
    public let gameCenterID: String
    public let titleKey: String
    public let fallbackTitle: String
    public let target: Int
    public let gems: Int
    public let metric: (PlayerProfile) -> Int
}

public enum Achievements {
    public static let all: [Achievement] = [
        .init(id: "first_run", gameCenterID: "speedrush.ach.first_run", titleKey: "ach.first_run", fallbackTitle: "Green Light", target: 1, gems: 5) { $0.totals.runs },
        .init(id: "km_1", gameCenterID: "speedrush.ach.km1", titleKey: "ach.km1", fallbackTitle: "First Kilometre", target: 1000, gems: 5) { Int($0.bestDistance) },
        .init(id: "km_5", gameCenterID: "speedrush.ach.km5", titleKey: "ach.km5", fallbackTitle: "Long Haul", target: 5000, gems: 15) { Int($0.bestDistance) },
        .init(id: "km_10", gameCenterID: "speedrush.ach.km10", titleKey: "ach.km10", fallbackTitle: "Road Legend", target: 10000, gems: 30) { Int($0.bestDistance) },
        .init(id: "total_100k", gameCenterID: "speedrush.ach.total100k", titleKey: "ach.total100k", fallbackTitle: "100 km Club", target: 100_000, gems: 25) { Int($0.totals.distance) },
        .init(id: "near_100", gameCenterID: "speedrush.ach.near100", titleKey: "ach.near100", fallbackTitle: "Paint Swapper", target: 100, gems: 10) { $0.totals.nearMisses },
        .init(id: "near_1000", gameCenterID: "speedrush.ach.near1000", titleKey: "ach.near1000", fallbackTitle: "Needle Threader", target: 1000, gems: 30) { $0.totals.nearMisses },
        .init(id: "combo_10", gameCenterID: "speedrush.ach.combo10", titleKey: "ach.combo10", fallbackTitle: "Combo King", target: 10, gems: 20) { $0.bestCombo },
        .init(id: "coins_1000", gameCenterID: "speedrush.ach.coins1000", titleKey: "ach.coins1000", fallbackTitle: "Coin Collector", target: 1000, gems: 10) { $0.totals.coins },
        .init(id: "nitro_100", gameCenterID: "speedrush.ach.nitro100", titleKey: "ach.nitro100", fallbackTitle: "Nitro Junkie", target: 100, gems: 10) { $0.totals.nitroUses },
        .init(id: "cars_5", gameCenterID: "speedrush.ach.cars5", titleKey: "ach.cars5", fallbackTitle: "Collector", target: 5, gems: 20) { $0.ownedCars.count },
        .init(id: "level_10", gameCenterID: "speedrush.ach.level10", titleKey: "ach.level10", fallbackTitle: "Pro Driver", target: 10, gems: 15) { $0.level },
        .init(id: "world_tour", gameCenterID: "speedrush.ach.worldtour", titleKey: "ach.worldtour", fallbackTitle: "World Tour", target: 5, gems: 20) { $0.environmentsSeen.count },
        .init(id: "speed_300", gameCenterID: "speedrush.ach.speed300", titleKey: "ach.speed300", fallbackTitle: "Three Hundred", target: 300, gems: 15) { $0.topSpeedKmh }
    ]
}

public enum Leveling {
    public static func xpForLevel(_ level: Int) -> Int { Int(120 * pow(Double(level), 1.45)) }
    public static func xp(for run: RunStats) -> Int { Int(run.distance / 8) + run.nearMisses * 6 + run.coins }
}

/// Interstitial rules: only between runs, never after every crash, capped, never for Remove Ads owners,
/// never in the first runs of a fresh install.
public struct AdPolicy: Codable, Equatable, Sendable {
    public var runsSinceInterstitial = 0
    public var lastInterstitial: Date? = nil
    public var interstitialsToday = 0
    public var dayKey = ""
    public static let minRunsBetween = 3
    public static let minSecondsBetween: TimeInterval = 150
    public static let dailyCap = 8
    public static let graceRuns = 4
    public init() {}

    public mutating func recordRunEnded() { runsSinceInterstitial += 1 }

    public func shouldShowInterstitial(now: Date, totalRuns: Int, removeAds: Bool, today: String) -> Bool {
        if removeAds { return false }
        if totalRuns < Self.graceRuns { return false }
        if runsSinceInterstitial < Self.minRunsBetween { return false }
        if let last = lastInterstitial, now.timeIntervalSince(last) < Self.minSecondsBetween { return false }
        if dayKey == today && interstitialsToday >= Self.dailyCap { return false }
        return true
    }

    public mutating func recordInterstitialShown(now: Date, today: String) {
        runsSinceInterstitial = 0
        lastInterstitial = now
        if dayKey != today { dayKey = today; interstitialsToday = 0 }
        interstitialsToday += 1
    }
}
