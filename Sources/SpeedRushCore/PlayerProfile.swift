import Foundation

public struct Loadout: Codable, Equatable, Sendable {
    public var paint: String
    public var wheels = "wheels_silver"
    public var underglow = "glow_none"
    public var decal = "decal_none"
    public var spoiler: String
    public var nitroFlame = "flame_blue"
    public var trail = "trail_none"
    public init(paint: String, spoiler: String) { self.paint = paint; self.spoiler = spoiler }
    public func id(for kind: CosmeticKind) -> String {
        switch kind {
        case .paint: paint; case .wheels: wheels; case .underglow: underglow; case .decal: decal
        case .spoiler: spoiler; case .nitroFlame: nitroFlame; case .trail: trail
        }
    }
    public mutating func set(_ id: String, for kind: CosmeticKind) {
        switch kind {
        case .paint: paint = id; case .wheels: wheels = id; case .underglow: underglow = id; case .decal: decal = id
        case .spoiler: spoiler = id; case .nitroFlame: nitroFlame = id; case .trail: trail = id
        }
    }
}

public struct Totals: Codable, Equatable, Sendable {
    public var runs = 0
    public var distance = 0.0
    public var coins = 0
    public var nearMisses = 0
    public var overtakes = 0
    public var nitroUses = 0
    public var playSeconds = 0.0
    public init() {}
}

public enum SpendError: Error, Equatable { case notEnoughCoins, notEnoughGems, levelTooLow, alreadyOwned, notForSale }

public struct PlayerProfile: Codable, Equatable, Sendable {
    public var version = 1
    public var coins = 500
    public var gems = 20
    public var xp = 0
    public var level = 1
    public var ownedCars: Set<String> = ["pico"]
    public var selectedCar = "pico"
    public var loadouts: [String: Loadout] = [:]
    public var ownedCosmetics: Set<String> = Catalog.defaultOwnedCosmetics
    public var bestDistance = 0.0
    public var bestScore = 0
    public var bestCombo = 0
    public var topSpeedKmh = 0
    public var totals = Totals()
    public var environmentsSeen: Set<EnvironmentID> = []
    public var carRuns: [String: Int] = [:]
    // daily / weekly
    public var dailyDay = ""
    public var dailyMissions: [Mission] = []
    public var weekKey = ""
    public var weeklyMissions: [Mission] = []
    public var rewardStreak = 0              // consecutive days claimed
    public var lastRewardDay = ""
    public var rewardBonusClaimedDay = ""    // extra reward via rewarded ad
    public var claimedAchievements: Set<String> = []
    // purchases
    public var removeAds = false
    public var ownedProducts: Set<String> = []
    public var grantedTransactions: Set<UInt64> = []
    public var adPolicy = AdPolicy()
    public var firstLaunchDay = ""
    public var tutorialDone = false

    public init() {}

    // MARK: Cars & cosmetics
    public func owns(_ car: String) -> Bool { ownedCars.contains(car) }
    public func loadout(for car: String) -> Loadout {
        if let l = loadouts[car] { return l }
        let spec = Catalog.car(car)
        return Loadout(paint: spec.defaultPaint, spoiler: spec.stockSpoiler)
    }
    public func ownsCosmetic(_ id: String, car: String) -> Bool {
        if ownedCosmetics.contains(id) { return true }
        let spec = Catalog.car(car)
        return id == spec.defaultPaint || id == spec.stockSpoiler
    }

    public mutating func buyCar(_ id: String) throws {
        let spec = Catalog.car(id)
        if owns(id) { throw SpendError.alreadyOwned }
        switch spec.unlock {
        case .free: break
        case .coins(let price, let minLevel):
            if level < minLevel { throw SpendError.levelTooLow }
            if coins < price { throw SpendError.notEnoughCoins }
            coins -= price
        case .gems(let price), .limited(let price, _):
            if gems < price { throw SpendError.notEnoughGems }
            gems -= price
        }
        ownedCars.insert(id)
    }

    public mutating func select(_ car: String) { if owns(car) { selectedCar = car } }

    public mutating func buyCosmetic(_ id: String) throws {
        guard let c = Catalog.cosmetic(id) else { throw SpendError.notForSale }
        if ownedCosmetics.contains(id) { throw SpendError.alreadyOwned }
        if let price = c.coinPrice {
            if coins < price { throw SpendError.notEnoughCoins }
            coins -= price
        } else if let price = c.gemPrice {
            if gems < price { throw SpendError.notEnoughGems }
            gems -= price
        } else { throw SpendError.notForSale }
        ownedCosmetics.insert(id)
    }

    public mutating func equip(_ id: String, car: String) -> Bool {
        guard let c = Catalog.cosmetic(id), ownsCosmetic(id, car: car) else { return false }
        var l = loadout(for: car)
        l.set(id, for: c.kind)
        loadouts[car] = l
        return true
    }

    // MARK: Runs
    public struct RunReward: Equatable, Sendable {
        public var coins: Int
        public var xp: Int
        public var newBestDistance: Bool
        public var newBestScore: Bool
        public var leveledUp: Bool
        public var completedMissions: [String]
    }

    /// Applies a finished run; coinMultiplier is 2 when the player watched the "double coins" ad.
    public mutating func applyRun(_ run: RunStats, carID: String, now: Date = Date()) -> RunReward {
        refreshDaily(now: now)
        totals.runs += 1
        totals.distance += run.distance
        totals.coins += run.coins
        totals.nearMisses += run.nearMisses
        totals.overtakes += run.overtakes
        totals.nitroUses += run.nitroUses
        totals.playSeconds += run.duration
        carRuns[carID, default: 0] += 1
        environmentsSeen.formUnion(run.environmentsSeen)
        // pickups + distance + skill bonus (competitor reviews ask for score/skill to pay out, not just time)
        let earned = run.coins + Int(run.distance / 50) + run.nearMisses * 2 + run.bestCombo * 5
        coins += earned
        let newBestD = run.distance > bestDistance
        let newBestS = run.score > bestScore
        bestDistance = max(bestDistance, run.distance)
        bestScore = max(bestScore, run.score)
        bestCombo = max(bestCombo, run.bestCombo)
        topSpeedKmh = max(topSpeedKmh, run.topSpeedKmh)
        let gained = Leveling.xp(for: run)
        let before = level
        addXP(gained)
        let beforeDone = Set((dailyMissions + weeklyMissions).filter(\.isComplete).map(\.id))
        MissionFactory.apply(run, to: &dailyMissions)
        MissionFactory.apply(run, to: &weeklyMissions)
        let done = (dailyMissions + weeklyMissions).filter { $0.isComplete && !beforeDone.contains($0.id) }.map(\.id)
        adPolicy.recordRunEnded()
        return RunReward(coins: earned, xp: gained, newBestDistance: newBestD, newBestScore: newBestS, leveledUp: level > before, completedMissions: done)
    }

    public mutating func grantBonusCoins(_ n: Int) { coins += max(0, n) }

    public mutating func addXP(_ n: Int) {
        xp += n
        while xp >= Leveling.xpForLevel(level) {
            xp -= Leveling.xpForLevel(level)
            level += 1
            coins += 250
            gems += level % 5 == 0 ? 10 : 0
        }
    }

    // MARK: Daily / weekly
    public mutating func refreshDaily(now: Date, calendar: Calendar = .current) {
        let today = DayKey.key(now, calendar: calendar)
        if firstLaunchDay.isEmpty { firstLaunchDay = today }
        if dailyDay != today {
            dailyDay = today
            dailyMissions = MissionFactory.daily(dayKey: today, level: level)
        }
        let wk = DayKey.weekKey(now, calendar: calendar)
        if weekKey != wk {
            weekKey = wk
            weeklyMissions = MissionFactory.weekly(weekKey: wk)
        }
    }

    public mutating func claimMission(_ id: String) -> Bool {
        if let i = dailyMissions.firstIndex(where: { $0.id == id }), dailyMissions[i].isComplete, !dailyMissions[i].claimed {
            dailyMissions[i].claimed = true; coins += dailyMissions[i].rewardCoins; gems += dailyMissions[i].rewardGems; addXP(40); return true
        }
        if let i = weeklyMissions.firstIndex(where: { $0.id == id }), weeklyMissions[i].isComplete, !weeklyMissions[i].claimed {
            weeklyMissions[i].claimed = true; coins += weeklyMissions[i].rewardCoins; gems += weeklyMissions[i].rewardGems; addXP(150); return true
        }
        return false
    }

    /// Which ladder day (0...6) would be claimed today, honouring streak breaks.
    public func rewardIndex(today: String) -> Int {
        guard !lastRewardDay.isEmpty, let gap = DayKey.daysBetween(lastRewardDay, today) else { return 0 }
        if gap == 0 { return max(0, (rewardStreak - 1)) % 7 }
        if gap == 1 { return rewardStreak % 7 }
        return 0
    }
    public func canClaimReward(today: String) -> Bool { lastRewardDay != today }
    public var streakAlive: Bool { rewardStreak > 0 }

    @discardableResult
    public mutating func claimDailyReward(today: String) -> DailyRewardDay? {
        guard canClaimReward(today: today) else { return nil }
        let gap = lastRewardDay.isEmpty ? 99 : (DayKey.daysBetween(lastRewardDay, today) ?? 99)
        rewardStreak = gap == 1 ? rewardStreak + 1 : 1
        lastRewardDay = today
        let r = DailyRewards.ladder[(rewardStreak - 1) % 7]
        coins += r.coins; gems += r.gems
        return r
    }

    /// Extra daily reward for watching a rewarded ad (once per day, after the normal claim).
    @discardableResult
    public mutating func claimBonusReward(today: String) -> DailyRewardDay? {
        guard lastRewardDay == today, rewardBonusClaimedDay != today, rewardStreak > 0 else { return nil }
        rewardBonusClaimedDay = today
        let r = DailyRewards.ladder[(rewardStreak - 1) % 7]
        coins += r.coins; gems += r.gems
        return r
    }

    // MARK: Achievements
    public func achievementProgress(_ a: Achievement) -> Int { min(a.target, a.metric(self)) }
    public mutating func claimAchievement(_ id: String) -> Bool {
        guard let a = Achievements.all.first(where: { $0.id == id }), !claimedAchievements.contains(id), a.metric(self) >= a.target else { return false }
        claimedAchievements.insert(id); gems += a.gems; return true
    }

    // MARK: Purchases
    /// Grants a verified purchase exactly once per transaction. Restores re-grant ownership only.
    public mutating func grantPurchase(productID: String, transactionID: UInt64, isRestore: Bool) -> Bool {
        guard let p = Products.info(productID) else { return false }
        if p.kind == .nonConsumable {
            ownedProducts.insert(productID)
            if p.removesAds { removeAds = true }
            ownedCars.formUnion(p.cars)
            ownedCosmetics.formUnion(p.cosmetics)
        }
        if grantedTransactions.contains(transactionID) || isRestore { return false }
        grantedTransactions.insert(transactionID)
        gems += p.gems
        coins += p.coins
        return true
    }

    public mutating func revokeProduct(_ productID: String) {
        guard let p = Products.info(productID), p.kind == .nonConsumable else { return }
        ownedProducts.remove(productID)
        if p.removesAds { removeAds = false }
    }
}
