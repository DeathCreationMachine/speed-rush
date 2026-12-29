import XCTest
@testable import SpeedRushCore

final class ProfileTests: XCTestCase {
    func run(distance: Double = 1500, coins: Int = 40, near: Int = 5) -> RunStats {
        var r = RunStats(); r.distance = distance; r.coins = coins; r.nearMisses = near; r.score = Int(distance) + 500
        r.overtakes = 30; r.nitroUses = 2; r.bestCombo = 4; r.topSpeedKmh = 190; r.duration = 70; r.environmentsSeen = [.coastal]
        return r
    }

    func testCoinsPersistThroughCodable() throws {
        var p = PlayerProfile()
        _ = p.applyRun(run(), carID: "pico")
        let data = try JSONEncoder().encode(p)
        let q = try JSONDecoder().decode(PlayerProfile.self, from: data)
        XCTAssertEqual(p, q)
        XCTAssertEqual(q.coins, 500 + 40 + 30 + 5 * 2 + 4 * 5 + (q.level - 1) * 250)
        XCTAssertEqual(q.bestDistance, 1500)
    }

    func testCarUnlockRules() {
        var p = PlayerProfile()
        XCTAssertThrowsError(try p.buyCar("vela")) { XCTAssertEqual($0 as? SpendError, .notEnoughCoins) }
        p.coins = 3000
        XCTAssertNoThrow(try p.buyCar("vela"))
        XCTAssertTrue(p.owns("vela"))
        XCTAssertEqual(p.coins, 500)
        XCTAssertThrowsError(try p.buyCar("vela")) { XCTAssertEqual($0 as? SpendError, .alreadyOwned) }
        p.coins = 100_000
        XCTAssertThrowsError(try p.buyCar("vortex")) { XCTAssertEqual($0 as? SpendError, .levelTooLow) }
        p.level = 12
        XCTAssertNoThrow(try p.buyCar("vortex"))
        XCTAssertThrowsError(try p.buyCar("apex")) { XCTAssertEqual($0 as? SpendError, .notEnoughGems) }
        p.gems = 1000
        XCTAssertNoThrow(try p.buyCar("apex"))
        p.select("apex"); XCTAssertEqual(p.selectedCar, "apex")
        p.select("flare"); XCTAssertEqual(p.selectedCar, "apex", "cannot select an unowned car")
    }

    func testCosmeticsBuyAndEquip() {
        var p = PlayerProfile()
        XCTAssertFalse(p.equip("glow_cyan", car: "pico"))
        p.coins = 5000
        XCTAssertNoThrow(try p.buyCosmetic("glow_cyan"))
        XCTAssertTrue(p.equip("glow_cyan", car: "pico"))
        XCTAssertEqual(p.loadout(for: "pico").underglow, "glow_cyan")
        XCTAssertThrowsError(try p.buyCosmetic("paint_aurora")) { XCTAssertEqual($0 as? SpendError, .notForSale) }
        // a car's own default paint is usable without buying
        XCTAssertTrue(p.equip("paint_sun", car: "pico"))
    }

    func testPaidCarsAreNotUnfair() {
        let bestCoinCar = Catalog.cars.filter { if case .coins = $0.unlock { return true }; return false }
        let paid = Catalog.cars.filter { if case .coins = $0.unlock { return false }; if case .free = $0.unlock { return false }; return true }
        for kp in [\CarStats.acceleration, \CarStats.topSpeed, \CarStats.handling, \CarStats.nitro] {
            let maxCoin = bestCoinCar.map { $0.stats[keyPath: kp] }.max()!
            for c in paid { XCTAssertLessThanOrEqual(c.stats[keyPath: kp], maxCoin + 0.03, c.id) }
        }
        XCTAssertGreaterThanOrEqual(Catalog.cars.count, 12)
        XCTAssertEqual(Set(Catalog.cars.map(\.tier)), Set(CarTier.allCases))
    }

    func testDailyRewardStreak() {
        var p = PlayerProfile()
        XCTAssertEqual(p.claimDailyReward(today: "2030-01-01"), DailyRewards.ladder[0])
        XCTAssertNil(p.claimDailyReward(today: "2030-01-01"))
        XCTAssertEqual(p.claimDailyReward(today: "2030-01-02"), DailyRewards.ladder[1])
        XCTAssertEqual(p.rewardStreak, 2)
        XCTAssertNotNil(p.claimBonusReward(today: "2030-01-02"))
        XCTAssertNil(p.claimBonusReward(today: "2030-01-02"))
        // missed a day -> streak restarts
        XCTAssertEqual(p.rewardIndex(today: "2030-01-04"), 0)
        XCTAssertEqual(p.claimDailyReward(today: "2030-01-04"), DailyRewards.ladder[0])
        XCTAssertEqual(p.rewardStreak, 1)
    }

    func testMissionsProgressAndClaim() {
        var p = PlayerProfile()
        let now = Date(timeIntervalSince1970: 1_900_000_000)
        p.refreshDaily(now: now)
        XCTAssertEqual(p.dailyMissions.count, 3)
        XCTAssertEqual(p.weeklyMissions.count, 3)
        // same day -> same missions (seeded)
        let again = MissionFactory.daily(dayKey: p.dailyDay, level: 1)
        XCTAssertEqual(again.map(\.type), p.dailyMissions.map(\.type))
        for _ in 0..<12 { _ = p.applyRun(run(distance: 3000, coins: 170, near: 17), carID: "pico", now: now) }
        let done = p.dailyMissions.filter(\.isComplete)
        XCTAssertFalse(done.isEmpty)
        let coins = p.coins
        XCTAssertTrue(p.claimMission(done[0].id))
        XCTAssertFalse(p.claimMission(done[0].id))
        XCTAssertGreaterThan(p.coins, coins)
    }

    func testPurchaseGrantsOnceAndRestore() {
        var p = PlayerProfile()
        XCTAssertTrue(p.grantPurchase(productID: Products.gems550, transactionID: 1, isRestore: false))
        XCTAssertFalse(p.grantPurchase(productID: Products.gems550, transactionID: 1, isRestore: false))
        XCTAssertEqual(p.gems, 20 + 550)
        XCTAssertTrue(p.grantPurchase(productID: Products.bundleLegendary, transactionID: 2, isRestore: false))
        XCTAssertTrue(p.owns("flare"))
        XCTAssertTrue(p.ownedCosmetics.contains("flame_gold"))
        // fresh install restore: ownership back, no duplicate currency
        var fresh = PlayerProfile()
        XCTAssertFalse(fresh.grantPurchase(productID: Products.bundleLegendary, transactionID: 2, isRestore: true))
        XCTAssertTrue(fresh.owns("flare"))
        XCTAssertEqual(fresh.gems, 20)
        XCTAssertFalse(fresh.grantPurchase(productID: Products.removeAds, transactionID: 3, isRestore: true))
        XCTAssertTrue(fresh.removeAds)
        fresh.revokeProduct(Products.removeAds)
        XCTAssertFalse(fresh.removeAds)
    }

    func testInterstitialPolicy() {
        var a = AdPolicy()
        let t0 = Date(timeIntervalSince1970: 0)
        XCTAssertFalse(a.shouldShowInterstitial(now: t0, totalRuns: 2, removeAds: false, today: "d"), "grace runs")
        a.recordRunEnded(); a.recordRunEnded()
        XCTAssertFalse(a.shouldShowInterstitial(now: t0, totalRuns: 10, removeAds: false, today: "d"), "not after every crash")
        a.recordRunEnded()
        XCTAssertTrue(a.shouldShowInterstitial(now: t0, totalRuns: 10, removeAds: false, today: "d"))
        XCTAssertFalse(a.shouldShowInterstitial(now: t0, totalRuns: 10, removeAds: true, today: "d"))
        a.recordInterstitialShown(now: t0, today: "d")
        for _ in 0..<3 { a.recordRunEnded() }
        XCTAssertFalse(a.shouldShowInterstitial(now: t0.addingTimeInterval(60), totalRuns: 13, removeAds: false, today: "d"), "time gap")
        XCTAssertTrue(a.shouldShowInterstitial(now: t0.addingTimeInterval(200), totalRuns: 13, removeAds: false, today: "d"))
    }

    func testLevelUpAndAchievements() {
        var p = PlayerProfile()
        p.addXP(10_000)
        XCTAssertGreaterThan(p.level, 5)
        _ = p.applyRun(run(distance: 1200), carID: "pico")
        XCTAssertTrue(p.claimAchievement("first_run"))
        XCTAssertFalse(p.claimAchievement("first_run"))
        XCTAssertTrue(p.claimAchievement("km_1"))
        XCTAssertFalse(p.claimAchievement("km_5"))
    }

    func testProductsCatalogue() {
        XCTAssertEqual(Products.all.count, 12)
        XCTAssertEqual(Set(Products.identifiers).count, 12)
        for p in Products.all { for c in p.cosmetics { XCTAssertNotNil(Catalog.cosmetic(c), c) }; for car in p.cars { XCTAssertEqual(Catalog.car(car).id, car) } }
        for c in Catalog.cosmetics { if let pack = c.packOnly { XCTAssertNotNil(Products.bundleID(forTag: pack), pack) } }
    }
}
