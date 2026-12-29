import SwiftUI
import SceneKit
import CoreMotion
import SpeedRushCore

struct HUDState: Equatable {
    var score = 0
    var distance = 0.0
    var coins = 0
    var speedKmh = 0
    var nitro = 0.5
    var nitroActive = false
    var shield = 0.0
    var combo = 0
    var multiplier = 1.0
    var env: EnvironmentID = .coastal
}

struct Callout: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let color: Color
}

enum RacePhase: Equatable { case ready, racing, paused, crashed, results }

/// Owns one run: simulation, renderer, input, audio/haptics mapping and the end-of-run flow.
@MainActor
final class GameController: ObservableObject {
    @Published var hud = HUDState()
    @Published var phase: RacePhase = .ready
    @Published var callouts: [Callout] = []
    @Published var envBanner: String? = nil
    @Published var reward: PlayerProfile.RunReward? = nil
    @Published var doubled = false
    @Published var showHint = false
    private(set) var sim: RunSimulation
    let renderer: RaceRenderer
    private var link: CADisplayLink?
    private var lastTime: CFTimeInterval = 0
    private var hudTick = 0.0
    private let motion = CMMotionManager()
    private weak var app: AppModel?
    let car: CarSpec
    let startEnv: EnvironmentID
    var fixedScreenshotTime: Double? = nil

    init(app: AppModel, environment: EnvironmentID? = nil, seed: UInt64? = nil) {
        self.app = app
        let car = Catalog.car(app.profile.selectedCar)
        self.car = car
        let env = environment ?? Self.featuredEnvironment(runs: app.profile.totals.runs)
        startEnv = env
        let s = seed ?? UInt64.random(in: 1...UInt64.max / 2)
        let simulation = RunSimulation(car: car, seed: s, environment: env)
        sim = simulation
        renderer = RaceRenderer(car: car, loadout: app.profile.loadout(for: car.id), environment: env, tuning: simulation.tuning)
        hud.env = env
        showHint = !app.profile.tutorialDone
    }

    /// Rotates the starting region so every session shows something new; daily "event" region first.
    static func featuredEnvironment(runs: Int) -> EnvironmentID {
        let all = EnvironmentID.allCases
        return all[runs % all.count]
    }

    func start() {
        phase = .racing
        lastTime = 0
        link?.invalidate()
        let l = CADisplayLink(target: DisplayLinkProxy(self), selector: #selector(DisplayLinkProxy.tick(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
        AudioManager.shared.playMusic("music_race")
        AudioManager.shared.startEngine()
        if app?.settings.tilt == true, motion.isDeviceMotionAvailable {
            motion.deviceMotionUpdateInterval = 1.0 / 60
            motion.startDeviceMotionUpdates()
        }
        Analytics.track("run_start", ["car": car.id, "env": startEnv.rawValue])
        envBanner = Environments.profiles[startEnv].map { L($0.nameKey, $0.fallbackName) }
        Task { try? await Task.sleep(nanoseconds: 1_800_000_000); envBanner = nil }
    }

    func stop() {
        link?.invalidate(); link = nil
        motion.stopDeviceMotionUpdates()
        AudioManager.shared.stopEngine()
    }

    fileprivate func frame(_ ts: CFTimeInterval) {
        var dt = lastTime == 0 ? 1.0 / 60 : ts - lastTime
        lastTime = ts
        dt = min(dt, 1.0 / 20)
        guard phase == .racing || phase == .crashed else { return }
        var events: [RunEvent] = []
        if phase == .racing {
            if let m = motion.deviceMotion, app?.settings.tilt == true {
                events += sim.tilt(max(-1, min(1, m.gravity.x * 2.2)))
            }
            events += sim.step(dt)
        } else {
            _ = sim.step(dt)
        }
        renderer.update(sim: sim, dt: dt, events: events)
        for e in events { react(e) }
        AudioManager.shared.updateEngine(speedFraction: min(1, max(0, (sim.speed - 20) / 50)), nitro: sim.nitroActive)
        hudTick += dt
        if hudTick > 1.0 / 30 {
            hudTick = 0
            hud = HUDState(score: sim.stats.score, distance: sim.stats.distance, coins: sim.stats.coins, speedKmh: sim.speedKmh,
                           nitro: sim.nitroCharge, nitroActive: sim.nitroActive, shield: sim.shieldTime, combo: sim.combo,
                           multiplier: sim.scoreMultiplier, env: sim.environment)
        }
    }

    private func callout(_ text: String, _ color: Color) {
        let c = Callout(text: text, color: color)
        callouts.append(c)
        if callouts.count > 3 { callouts.removeFirst() }
        Task { try? await Task.sleep(nanoseconds: 1_100_000_000); callouts.removeAll { $0.id == c.id } }
    }

    private func react(_ e: RunEvent) {
        switch e {
        case .laneChange: Haptics.lane(); AudioManager.shared.play("lane", volume: 0.45)
            if showHint { showHint = false; app?.profile.tutorialDone = true; app?.save() }
        case .coin: Haptics.coin(); AudioManager.shared.play("coin", volume: 0.55, rate: Float(1 + Double(sim.stats.coins % 5) * 0.04))
        case .nitroPickup: Haptics.shield(); AudioManager.shared.play("shield", volume: 0.6); callout(L("hud.nitro_up", "+NITRO"), Theme.gem)
        case .shieldPickup: Haptics.shield(); AudioManager.shared.play("shield", volume: 0.8); callout(L("hud.shield", "SHIELD"), Theme.good)
        case .nitroStart: Haptics.nitro(); AudioManager.shared.play("nitro")
        case .nearMiss(let combo, _):
            Haptics.nearMiss(combo); AudioManager.shared.play("nearmiss", volume: 0.8, rate: Float(min(1.5, 1 + Double(combo) * 0.05)))
            callout(combo > 1 ? L("hud.near_combo", "NEAR MISS x%d", combo) : L("hud.near", "NEAR MISS"), combo >= 5 ? Theme.gold : .white)
        case .shieldHit: Haptics.crash(); AudioManager.shared.play("crash", volume: 0.5); callout(L("hud.smash", "SHIELD SMASH!"), Theme.good)
        case .crash:
            Haptics.crash(); AudioManager.shared.play("crash"); AudioManager.shared.stopEngine()
            phase = .crashed
            hud.score = sim.stats.score
            Task { try? await Task.sleep(nanoseconds: 1_100_000_000); if phase == .crashed { phase = .results } }
        case .environmentChanged(let env):
            envBanner = Environments.profiles[env].map { L($0.nameKey, $0.fallbackName) }
            AudioManager.shared.play("whoosh", volume: 0.6)
            Task { try? await Task.sleep(nanoseconds: 2_200_000_000); envBanner = nil }
        case .speedMilestone(let kmh): callout("\(kmh) KM/H", Theme.rush)
        default: break
        }
    }

    // MARK: Input
    func swipe(_ dir: Int) { guard phase == .racing else { return }; react(contentsOf: sim.steer(dir)) }
    func nitro() { guard phase == .racing else { return }; react(contentsOf: sim.fireNitro()) }
    private func react(contentsOf events: [RunEvent]) { for e in events { react(e) } }

    func pause() { guard phase == .racing else { return }; phase = .paused; AudioManager.shared.stopEngine() }
    func resume() { guard phase == .paused else { return }; lastTime = 0; phase = .racing; AudioManager.shared.startEngine() }

    // MARK: End of run
    var canRevive: Bool { sim.canRevive }

    func revive(viaAd: Bool) {
        guard sim.canRevive else { return }
        let doRevive = { [weak self] in
            guard let self else { return }
            let ev = self.sim.revive()
            self.renderer.update(sim: self.sim, dt: 0, events: ev)
            self.phase = .racing
            self.lastTime = 0
            AudioManager.shared.startEngine()
            AudioManager.shared.play("reward")
        }
        if viaAd {
            AdsManager.shared.showRewarded(placement: "revive") { [weak self] ok in
                if ok { doRevive() } else { self?.app?.toast = L("ads.unavailable", "No ad available right now - try again in a moment") }
            }
        } else { doRevive() }
    }

    func reviveWithGems(cost: Int) -> Bool {
        guard let app, app.profile.gems >= cost, sim.canRevive else { return false }
        app.profile.gems -= cost
        app.save()
        revive(viaAd: false)
        return true
    }

    /// Banks the run (once) and returns the reward summary.
    func finalize() {
        guard reward == nil, let app else { return }
        reward = app.finishRun(sim.stats, car: car.id)
        stop()
    }

    func doubleCoins() {
        guard let app, !doubled, let r = reward else { return }
        AdsManager.shared.showRewarded(placement: "double_coins") { [weak self] ok in
            guard let self else { return }
            guard ok else { app.toast = L("ads.unavailable", "No ad available right now - try again in a moment"); return }
            app.profile.grantBonusCoins(r.coins)
            app.save()
            self.doubled = true
            Haptics.success(); AudioManager.shared.play("reward")
        }
    }

    /// Optional interstitial between runs (never mid-run, capped by AdPolicy, only if loaded).
    func betweenRuns(_ next: @escaping () -> Void) {
        guard let app else { next(); return }
        AdsManager.shared.startIfNeeded(from: UIApplication.topViewController())
        if app.shouldShowInterstitial() && AdsManager.shared.interstitialReady {
            app.interstitialShown()
            AdsManager.shared.showInterstitialIfReady(placement: "between_runs", completion: next)
        } else { next() }
    }

    /// For screenshot tests: advance the simulation deterministically.
    func simulate(seconds: Double, steerPattern: Bool = true, nitroAt: Double? = nil) {
        var t = 0.0
        let dt = 1.0 / 60
        var lastSteer = 0.0
        while t < seconds {
            if steerPattern {
                // dodge: if a car is ahead in our lane, move to a free lane
                let ahead = sim.traffic.filter { $0.lane == sim.playerLane && $0.z - sim.stats.distance > 5 && $0.z - sim.stats.distance < 45 }
                if !ahead.isEmpty, t - lastSteer > 0.35 {
                    let options = [sim.playerLane - 1, sim.playerLane + 1].filter { l in l >= 0 && l < sim.tuning.laneCount &&
                        !sim.traffic.contains { $0.lane == l && abs($0.z - sim.stats.distance) < 30 } }
                    if let l = options.first { _ = sim.steer(l - sim.playerLane); lastSteer = t }
                }
            }
            if let n = nitroAt, t >= n, !sim.nitroActive { sim.debugSetNitro(1); _ = sim.fireNitro() }
            let ev = sim.step(dt)
            if sim.state == .crashed { break }
            if t > seconds - 0.5 { renderer.update(sim: sim, dt: dt, events: ev.filter { if case .crash = $0 { return true }; return false }) }
            t += dt
        }
        renderer.update(sim: sim, dt: dt, events: [])
        hud = HUDState(score: sim.stats.score, distance: sim.stats.distance, coins: sim.stats.coins, speedKmh: sim.speedKmh,
                       nitro: sim.nitroCharge, nitroActive: sim.nitroActive, shield: sim.shieldTime, combo: sim.combo, multiplier: sim.scoreMultiplier, env: sim.environment)
    }
}

/// Avoids a retain cycle between CADisplayLink and the controller.
final class DisplayLinkProxy: NSObject {
    weak var target: GameController?
    init(_ t: GameController) { target = t }
    @MainActor @objc func tick(_ link: CADisplayLink) { target?.frame(link.timestamp) }
}
