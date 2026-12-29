import SwiftUI
import SpeedRushCore

enum Screen: Equatable { case home, race, garage, shop, missions, daily, settings }

struct LaunchArgs {
    static let args = ProcessInfo.processInfo.arguments
    static var uiTesting: Bool { args.contains("-ui-testing") }
    static func value(_ key: String) -> String? {
        guard let i = args.firstIndex(of: key), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
}

struct GameSettings: Codable, Equatable {
    var music: Double = 0.7
    var sfx: Double = 0.9
    var haptics = true
    var tilt = false
    var language: AppLanguage = .system
    var analytics = true
    var reduceMotion = false
}

@MainActor
final class AppModel: ObservableObject {
    @Published var profile = PlayerProfile()
    @Published var settings = GameSettings()
    @Published var screen: Screen = .home
    @Published var toast: String? = nil
    @Published var languageVersion = 0
    @Published var pendingAdBreak = false
    @Published var raceID = UUID()
    var uiRaceFixtureUsed = false
    let store = StoreManager()
    let gameCenter = GameCenterManager.shared
    private var saveTask: Task<Void, Never>?

    private static var saveURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("profile.json")
    }

    init() {
        load()
        applySettings()
        profile.refreshDaily(now: Date())
        store.grant = { [weak self] id, tx, restore in
            guard let self else { return false }
            let fresh = self.profile.grantPurchase(productID: id, transactionID: tx, isRestore: restore)
            self.save()
            return fresh
        }
        store.revoke = { [weak self] id in self?.profile.revokeProduct(id); self?.save() }
        if LaunchArgs.uiTesting { configureForUITests() }
    }

    func boot() {
        if !LaunchArgs.uiTesting {
            store.start()
            gameCenter.authenticate()
        }
        Analytics.start(enabled: settings.analytics && !LaunchArgs.uiTesting)
        Analytics.track("session_start", ["level": profile.level, "runs": profile.totals.runs, "car": profile.selectedCar])
        AudioManager.shared.playMusic("music_menu")
        Haptics.prepare()
    }

    // MARK: Persistence
    func load() {
        if let data = try? Data(contentsOf: Self.saveURL), let p = try? JSONDecoder().decode(PlayerProfile.self, from: data) { profile = p }
        if let data = UserDefaults.standard.data(forKey: "settings"), let s = try? JSONDecoder().decode(GameSettings.self, from: data) { settings = s }
    }

    func save() {
        let p = profile
        let url = Self.saveURL
        saveTask?.cancel()
        saveTask = Task.detached(priority: .utility) {
            if let data = try? JSONEncoder().encode(p) { try? data.write(to: url, options: .atomic) }
        }
    }

    func saveSettings() {
        if let d = try? JSONEncoder().encode(settings) { UserDefaults.standard.set(d, forKey: "settings") }
        applySettings()
    }

    func applySettings() {
        AudioManager.shared.musicVolume = Float(settings.music)
        AudioManager.shared.sfxVolume = Float(settings.sfx)
        Haptics.enabled = settings.haptics
        if Lang.current != settings.language { Lang.current = settings.language; languageVersion += 1 }
        Analytics.enabled = settings.analytics
    }

    // MARK: Navigation
    func go(_ s: Screen) {
        AudioManager.shared.play("tap", volume: 0.6)
        Haptics.tap()
        withAnimation(.easeInOut(duration: 0.22)) { screen = s }
        gameCenter.setAccessPoint(visible: s == .home)
        if s == .home { AudioManager.shared.playMusic("music_menu") }
    }

    func restartRace() {
        raceID = UUID()
        if screen != .race { go(.race) }
    }

    func startRace() {
        raceID = UUID()
        go(.race)
    }

    var today: String { DayKey.key(Date()) }
    var dailyAvailable: Bool { profile.canClaimReward(today: today) }
    var missionsClaimable: Int {
        let m = (profile.dailyMissions + profile.weeklyMissions).filter { $0.isComplete && !$0.claimed }.count
        let a = Achievements.all.filter { !profile.claimedAchievements.contains($0.id) && profile.achievementProgress($0) >= $0.target }.count
        return m + a
    }

    // MARK: Economy actions
    func buyCar(_ id: String) -> Bool {
        do {
            try profile.buyCar(id)
            profile.select(id)
            save()
            Haptics.success(); AudioManager.shared.play("unlock")
            Analytics.track("car_unlocked", ["car": id])
            gameCenter.report(profile: profile)
            return true
        } catch let e as SpendError {
            Haptics.warning()
            switch e {
            case .notEnoughCoins: toast = L("err.coins", "Not enough coins yet - keep racing!")
            case .notEnoughGems: toast = L("err.gems", "Not enough Rush Gems")
            case .levelTooLow: toast = L("err.level", "Reach the required level first")
            default: break
            }
            return false
        } catch { return false }
    }

    func buyCosmetic(_ id: String, car: String) -> Bool {
        do {
            try profile.buyCosmetic(id)
            _ = profile.equip(id, car: car)
            save()
            Haptics.success(); AudioManager.shared.play("unlock")
            Analytics.track("cosmetic_bought", ["id": id])
            return true
        } catch let e as SpendError {
            Haptics.warning()
            toast = e == .notEnoughGems ? L("err.gems", "Not enough Rush Gems") : (e == .notEnoughCoins ? L("err.coins", "Not enough coins yet - keep racing!") : nil)
            return false
        } catch { return false }
    }

    func equip(_ id: String, car: String) {
        if profile.equip(id, car: car) {
            save(); Haptics.tap()
            Analytics.track("cosmetic_equipped", ["id": id, "car": car])
        }
    }

    func select(_ car: String) { profile.select(car); save(); Haptics.tap() }

    func claimDaily() -> DailyRewardDay? {
        let r = profile.claimDailyReward(today: today)
        if r != nil {
            save(); Haptics.success(); AudioManager.shared.play("reward")
            Analytics.track("daily_reward_claimed", ["streak": profile.rewardStreak])
        }
        return r
    }

    func claimDailyBonusViaAd(completion: @escaping (Bool) -> Void) {
        AdsManager.shared.showRewarded(placement: "daily_bonus") { [weak self] ok in
            guard let self else { return }
            if ok, self.profile.claimBonusReward(today: self.today) != nil {
                self.save(); Haptics.success(); AudioManager.shared.play("reward")
            }
            if !ok { self.toast = L("ads.unavailable", "No ad available right now - try again in a moment") }
            completion(ok)
        }
    }

    func claimMission(_ id: String) {
        if profile.claimMission(id) { save(); Haptics.success(); AudioManager.shared.play("reward"); Analytics.track("mission_claimed", ["id": id]) }
    }

    func claimAchievement(_ id: String) {
        if profile.claimAchievement(id) { save(); Haptics.success(); AudioManager.shared.play("reward") }
    }

    // MARK: Runs
    func finishRun(_ stats: RunStats, car: String) -> PlayerProfile.RunReward {
        let reward = profile.applyRun(stats, carID: car)
        save()
        gameCenter.submit(score: stats.score, distance: Int(stats.distance))
        gameCenter.report(profile: profile)
        Analytics.track("run_end", ["distance": Int(stats.distance), "score": stats.score, "coins": stats.coins,
                                    "near_misses": stats.nearMisses, "duration": Int(stats.duration), "car": car,
                                    "revived": stats.revived, "top_kmh": stats.topSpeedKmh])
        return reward
    }

    func shouldShowInterstitial() -> Bool {
        profile.adPolicy.shouldShowInterstitial(now: Date(), totalRuns: profile.totals.runs, removeAds: profile.removeAds, today: today)
    }

    func interstitialShown() { profile.adPolicy.recordInterstitialShown(now: Date(), today: today); save() }

    // MARK: UI test fixtures
    private func configureForUITests() {
        AdsManager.shared.disabledForTesting = true
        var p = PlayerProfile()
        p.coins = 48_250; p.gems = 340; p.level = 14; p.xp = 900
        p.ownedCars = ["pico", "vela", "bolt", "strix", "kestrel", "vortex", "halcyon"]
        p.selectedCar = "vortex"
        p.ownedCosmetics.formUnion(["glow_cyan", "wheels_black", "decal_stripes", "spoiler_wing", "paint_blaze", "flame_purple"])
        p.bestDistance = 8_420; p.bestScore = 61_380; p.bestCombo = 9; p.topSpeedKmh = 286
        p.totals.runs = 57; p.totals.distance = 182_000; p.totals.nearMisses = 640; p.totals.coins = 3_900; p.totals.nitroUses = 120
        p.environmentsSeen = Set(EnvironmentID.allCases)
        var l = Loadout(paint: "paint_blaze", spoiler: "spoiler_wing"); l.underglow = "glow_cyan"; l.decal = "decal_stripes"
        p.loadouts["vortex"] = l
        p.rewardStreak = 3; p.lastRewardDay = DayKey.key(Date().addingTimeInterval(-86_400))
        p.refreshDaily(now: Date())
        if p.dailyMissions.count == 3 {
            p.dailyMissions[0].progress = p.dailyMissions[0].target
            p.dailyMissions[1].progress = p.dailyMissions[1].target / 2
        }
        if p.weeklyMissions.count == 3 { p.weeklyMissions[0].progress = p.weeklyMissions[0].target / 3 }
        p.tutorialDone = true
        profile = p
        if let lang = LaunchArgs.value("-lang") { settings.language = lang == "ar" ? .arabic : .english; applySettings() }
        switch LaunchArgs.value("-screen") ?? "home" {
        case "garage": screen = .garage
        case "shop": screen = .shop
        case "missions": screen = .missions
        case "daily": screen = .daily
        case "settings": screen = .settings
        case "race", "nitro", "crash": screen = .race
        default: screen = .home
        }
    }
}
