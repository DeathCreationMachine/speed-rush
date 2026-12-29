import Foundation

/// Tunable feel parameters in one place.
public struct Tuning: Sendable {
    public var laneCount = 4
    public var laneWidth = 3.6
    public var startSpeed = 24.0          // m/s at run start (~86 km/h)
    public var baseMaxSpeed = 50.0        // m/s cruise cap before car bonus (~180 km/h)
    public var speedRampDistance = 6000.0 // metres to reach the cruise cap
    public var nitroBoost = 0.42          // +42% speed while boosting
    public var nitroDrainPerSec = 0.30    // of a full tank, scaled by car nitro capacity
    public var nitroMinToFire = 0.2
    public var nitroPickupCharge = 0.4
    public var nearMissCharge = 0.07
    public var shieldDuration = 8.0
    public var ghostAfterRevive = 2.5
    public var comboWindow = 3.2
    public var nearMissGap = 1.15         // metres of clear air that still counts as a near miss
    public var spawnAhead = 240.0
    public var despawnBehind = 30.0
    public var playerLength = 4.5
    public var playerWidth = 1.95
    public init() {}
}

public enum TrafficKind: String, CaseIterable, Sendable {
    case sedan, taxi, suv, van, truck, bus, sports
    public var length: Double {
        switch self { case .sedan, .taxi: 4.6; case .suv: 4.8; case .van: 5.2; case .truck: 7.4; case .bus: 10.6; case .sports: 4.5 }
    }
    public var width: Double {
        switch self { case .sedan, .taxi: 1.85; case .suv: 1.95; case .van: 2.0; case .truck: 2.45; case .bus: 2.55; case .sports: 1.95 }
    }
}

public struct TrafficCar: Identifiable, Sendable {
    public let id: Int
    public var kind: TrafficKind
    public var lane: Int
    public var x: Double
    public var z: Double
    public var speed: Double
    public var passed = false
    public var knocked = false      // hit while shielded: flies off the road
    public var knockVX = 0.0
    public var knockSpin = 0.0
    public var colorIndex: Int
    /// Lane change (harder difficulty): target lane and progress.
    public var targetLane: Int
    public var signal: Int = 0       // -1 left, +1 right, 0 none
    public var signalTimer = 0.0
}

public enum PickupKind: String, Sendable { case coin, nitro, shield }

public struct Pickup: Identifiable, Sendable {
    public let id: Int
    public let kind: PickupKind
    public let lane: Int
    public let z: Double
    public var taken = false
}

public enum RunEvent: Equatable, Sendable {
    case laneChange(direction: Int)
    case coin(total: Int)
    case nitroPickup
    case shieldPickup
    case nitroStart
    case nitroEnd
    case nearMiss(combo: Int, carID: Int)
    case overtake
    case shieldHit(carID: Int)
    case shieldEnd
    case crash(carID: Int)
    case revive
    case environmentChanged(EnvironmentID)
    case speedMilestone(kmh: Int)
}

public enum RunState: Equatable, Sendable { case countdown, running, crashed }

public struct RunStats: Codable, Equatable, Sendable {
    public var distance = 0.0
    public var coins = 0
    public var score = 0
    public var nearMisses = 0
    public var bestCombo = 0
    public var overtakes = 0
    public var nitroUses = 0
    public var shieldsUsed = 0
    public var topSpeedKmh = 0
    public var duration = 0.0
    public var revived = false
    public var environmentsSeen: Set<EnvironmentID> = []
    public init() {}
}

/// The whole racing ruleset, free of SceneKit so it runs in unit tests on Linux.
public final class RunSimulation {
    public let tuning: Tuning
    public let car: CarSpec
    public private(set) var state: RunState = .countdown
    public private(set) var countdown: Double
    public private(set) var stats = RunStats()
    public private(set) var traffic: [TrafficCar] = []
    public private(set) var pickups: [Pickup] = []
    public private(set) var playerLane: Int
    public private(set) var playerX: Double
    public private(set) var speed: Double
    public private(set) var nitroCharge = 0.5
    public private(set) var nitroActive = false
    public private(set) var shieldTime = 0.0
    public private(set) var ghostTime = 0.0
    public private(set) var combo = 0
    public private(set) var comboTimer = 0.0
    public private(set) var environment: EnvironmentID
    public private(set) var crashedInto: Int? = nil
    public let startEnvironment: EnvironmentID
    public var scoreMultiplier: Double { (1.0 + 0.25 * Double(min(combo, 12))) * (nitroActive ? 2.0 : 1.0) }
    public var difficulty: Double { min(1.0, stats.distance / 9000.0) }
    public var speedKmh: Int { Int((speed * 3.6).rounded()) }
    public var lateralVelocity: Double = 0

    private var rng: SeededRNG
    private var nextID = 1
    private var spawnZ: Double
    private var coinRunZ: Double
    private var powerZ: Double
    private var scoreAccumulator = 0.0
    private var lastMilestone = 0
    private let carTopBonus: Double
    private let lateralSpeed: Double
    private let accel: Double
    private let nitroScale: Double

    public init(car: CarSpec, seed: UInt64, environment: EnvironmentID = .coastal, tuning: Tuning = Tuning(), countdown: Double = 0) {
        self.tuning = tuning
        self.car = car
        self.rng = SeededRNG(seed: seed)
        self.startEnvironment = environment
        self.environment = environment
        self.countdown = countdown
        self.state = countdown > 0 ? .countdown : .running
        playerLane = tuning.laneCount / 2 - (tuning.laneCount % 2 == 0 ? 1 : 0)
        playerX = 0
        speed = tuning.startSpeed
        spawnZ = 70
        coinRunZ = 40
        powerZ = 260
        carTopBonus = (car.stats.topSpeed - 0.5) * 0.16          // +-8% cap
        lateralSpeed = 10.0 + car.stats.handling * 6.0            // m/s sideways
        accel = 5.0 + car.stats.acceleration * 5.0                // m/s^2 towards target speed
        nitroScale = 0.75 + car.stats.nitro * 0.5                 // tank size
        playerX = laneX(playerLane)
        stats.environmentsSeen.insert(environment)
        fillAhead()
    }

    public func laneX(_ lane: Int) -> Double {
        (Double(lane) - Double(tuning.laneCount - 1) / 2.0) * tuning.laneWidth
    }

    public var targetSpeed: Double {
        let ramp = min(1.0, stats.distance / tuning.speedRampDistance)
        let cruise = tuning.startSpeed + (tuning.baseMaxSpeed * (1 + carTopBonus) - tuning.startSpeed) * ramp
        return cruise * (nitroActive ? 1 + tuning.nitroBoost : 1)
    }

    // MARK: - Input
    @discardableResult
    public func steer(_ direction: Int) -> [RunEvent] {
        guard state == .running else { return [] }
        let target = max(0, min(tuning.laneCount - 1, playerLane + direction))
        guard target != playerLane else { return [] }
        playerLane = target
        return [.laneChange(direction: direction)]
    }

    /// Tilt: -1...1 picks a lane directly.
    public func tilt(_ value: Double) -> [RunEvent] {
        guard state == .running else { return [] }
        let n = Double(tuning.laneCount)
        let lane = Int(((value + 1) / 2 * n).rounded(.down))
        let clamped = max(0, min(tuning.laneCount - 1, lane))
        if clamped != playerLane {
            let dir = clamped > playerLane ? 1 : -1
            playerLane = clamped
            return [.laneChange(direction: dir)]
        }
        return []
    }

    @discardableResult
    public func fireNitro() -> [RunEvent] {
        guard state == .running, !nitroActive, nitroCharge >= tuning.nitroMinToFire else { return [] }
        nitroActive = true
        stats.nitroUses += 1
        return [.nitroStart]
    }

    public var canRevive: Bool { state == .crashed && !stats.revived }

    public func revive() -> [RunEvent] {
        guard canRevive else { return [] }
        stats.revived = true
        state = .running
        crashedInto = nil
        ghostTime = tuning.ghostAfterRevive
        speed = max(tuning.startSpeed, speed * 0.6)
        let z = stats.distance
        traffic.removeAll { $0.z > z - 10 && $0.z < z + 90 }
        return [.revive]
    }

    // MARK: - Step
    public func step(_ dtIn: Double) -> [RunEvent] {
        var events: [RunEvent] = []
        let dt = min(dtIn, 1.0 / 20.0)
        switch state {
        case .crashed:
            // knocked cars keep tumbling for visuals
            for i in traffic.indices where traffic[i].knocked { traffic[i].x += traffic[i].knockVX * dt; traffic[i].z += traffic[i].speed * dt }
            return events
        case .countdown:
            countdown -= dt
            if countdown <= 0 { state = .running }
            return events
        case .running: break
        }
        stats.duration += dt
        // speed
        let ts = targetSpeed
        let a = ts > speed ? accel * (nitroActive ? 1.8 : 1.0) : accel * 1.4
        speed += max(-a * dt, min(a * dt, ts - speed))
        let kmh = speedKmh
        stats.topSpeedKmh = max(stats.topSpeedKmh, kmh)
        let milestone = (kmh / 50) * 50
        if milestone >= 150 && milestone > lastMilestone { lastMilestone = milestone; events.append(.speedMilestone(kmh: milestone)) }
        // move player
        let prevDistance = stats.distance
        stats.distance += speed * dt
        let tx = laneX(playerLane)
        let dx = tx - playerX
        let step = lateralSpeed * dt
        lateralVelocity = abs(dx) <= step ? dx / dt : (dx > 0 ? lateralSpeed : -lateralSpeed)
        playerX = abs(dx) <= step ? tx : playerX + (dx > 0 ? step : -step)
        // nitro / shield / ghost / combo timers
        if nitroActive {
            nitroCharge -= tuning.nitroDrainPerSec / nitroScale * dt
            if nitroCharge <= 0 { nitroCharge = 0; nitroActive = false; events.append(.nitroEnd) }
        }
        if shieldTime > 0 { shieldTime -= dt; if shieldTime <= 0 { shieldTime = 0; events.append(.shieldEnd) } }
        if ghostTime > 0 { ghostTime = max(0, ghostTime - dt) }
        if combo > 0 { comboTimer -= dt; if comboTimer <= 0 { combo = 0 } }
        // environment
        let env = Environments.environment(start: startEnvironment, distance: stats.distance)
        if env != environment { environment = env; stats.environmentsSeen.insert(env); events.append(.environmentChanged(env)) }
        // traffic movement
        let pz = stats.distance
        for i in traffic.indices {
            if traffic[i].knocked {
                traffic[i].x += traffic[i].knockVX * dt
                traffic[i].z += traffic[i].speed * dt
                traffic[i].knockSpin += dt * 6
                continue
            }
            // keep distance to the car ahead in the same lane
            var sp = traffic[i].speed
            for j in traffic.indices where j != i && !traffic[j].knocked && traffic[j].lane == traffic[i].lane {
                let gap = traffic[j].z - traffic[i].z
                if gap > 0 && gap < (traffic[i].kind.length + traffic[j].kind.length) / 2 + 6 { sp = min(sp, traffic[j].speed) }
            }
            traffic[i].speed = sp
            traffic[i].z += sp * dt
            // lane changes
            if traffic[i].signal != 0 {
                traffic[i].signalTimer -= dt
                if traffic[i].signalTimer <= 0 { traffic[i].lane = traffic[i].targetLane; traffic[i].signal = 0 }
            }
            let txx = laneX(traffic[i].lane)
            let ddx = txx - traffic[i].x
            let s = 2.2 * dt
            traffic[i].x = abs(ddx) <= s ? txx : traffic[i].x + (ddx > 0 ? s : -s)
        }
        // collisions & near misses
        let halfL = tuning.playerLength / 2
        let halfW = tuning.playerWidth / 2
        for i in traffic.indices where !traffic[i].knocked {
            let c = traffic[i]
            let relZ = c.z - pz
            let ox = abs(c.x - playerX) - (c.kind.width / 2 + halfW)
            let oz = abs(relZ) - (c.kind.length / 2 + halfL)
            if ox < -0.12 && oz < -0.2 {
                if ghostTime > 0 { continue }
                if shieldTime > 0 {
                    traffic[i].knocked = true
                    traffic[i].knockVX = (c.x >= playerX ? 1 : -1) * 14
                    traffic[i].speed = speed * 0.5
                    shieldTime = 0
                    stats.shieldsUsed += 1
                    events.append(.shieldHit(carID: c.id))
                    events.append(.shieldEnd)
                    continue
                }
                state = .crashed
                crashedInto = c.id
                nitroActive = false
                combo = 0
                finalizeScore()
                events.append(.crash(carID: c.id))
                return events
            }
            // passed this frame?
            if !c.passed && relZ + c.kind.length / 2 < -halfL {
                traffic[i].passed = true
                stats.overtakes += 1
                events.append(.overtake)
                if ox < tuning.nearMissGap && ox > -0.12 && ghostTime <= 0 {
                    combo += 1
                    comboTimer = tuning.comboWindow
                    stats.nearMisses += 1
                    stats.bestCombo = max(stats.bestCombo, combo)
                    nitroCharge = min(1, nitroCharge + tuning.nearMissCharge)
                    scoreAccumulator += Double(50 * combo)
                    events.append(.nearMiss(combo: combo, carID: c.id))
                }
            }
        }
        // pickups
        for i in pickups.indices where !pickups[i].taken {
            let p = pickups[i]
            if abs(p.z - pz) < 2.6 && abs(laneX(p.lane) - playerX) < 1.7 {
                pickups[i].taken = true
                switch p.kind {
                case .coin: stats.coins += 1; scoreAccumulator += 10; events.append(.coin(total: stats.coins))
                case .nitro: nitroCharge = min(1, nitroCharge + tuning.nitroPickupCharge); events.append(.nitroPickup)
                case .shield: shieldTime = tuning.shieldDuration; events.append(.shieldPickup)
                }
            }
        }
        // score: 1 point per metre, scaled by combo and nitro
        scoreAccumulator += (stats.distance - prevDistance) * scoreMultiplier
        stats.score = Int(scoreAccumulator)
        // recycle
        traffic.removeAll { $0.z < pz - tuning.despawnBehind || abs($0.x) > 40 }
        pickups.removeAll { $0.z < pz - tuning.despawnBehind || $0.taken && $0.z < pz - 2 }
        fillAhead()
        maybeLaneChanges()
        return events
    }

    private func finalizeScore() { stats.score = Int(scoreAccumulator) }

    // MARK: - Spawning
    private func trafficSpeedRange() -> (Double, Double) {
        let d = difficulty
        return (14 + 6 * d, 21 + 8 * d)
    }

    private func pickKind() -> TrafficKind {
        let r = rng.unit()
        switch r {
        case ..<0.34: return .sedan
        case ..<0.48: return .taxi
        case ..<0.62: return .suv
        case ..<0.72: return .van
        case ..<0.84: return .truck
        case ..<0.92: return .bus
        default: return .sports
        }
    }

    private func fillAhead() {
        let horizon = stats.distance + tuning.spawnAhead
        while spawnZ < horizon {
            spawnRow(at: spawnZ)
            let d = difficulty
            spawnZ += rng.range(34 - 16 * d, 48 - 20 * d)
        }
        while coinRunZ < horizon { spawnCoins(at: coinRunZ) }
        while powerZ < horizon {
            let kind: PickupKind = rng.chance(0.62) ? .nitro : .shield
            let lane = freeLane(near: powerZ, preferred: rng.int(tuning.laneCount))
            pickups.append(Pickup(id: newID(), kind: kind, lane: lane, z: powerZ))
            powerZ += rng.range(300, 460)
        }
    }

    private func newID() -> Int { defer { nextID += 1 }; return nextID }

    private func laneBlocked(_ lane: Int, near z: Double, margin: Double) -> Bool {
        traffic.contains { $0.lane == lane && abs($0.z - z) < margin + $0.kind.length / 2 }
    }

    private func freeLane(near z: Double, preferred: Int) -> Int {
        let order = (0..<tuning.laneCount).sorted { abs($0 - preferred) < abs($1 - preferred) }
        return order.first { !laneBlocked($0, near: z, margin: 6) } ?? preferred
    }

    private func spawnRow(at z: Double) {
        let d = difficulty
        let n = tuning.laneCount
        // How many lanes this row blocks: never all of them.
        let maxBlocked = n - 1
        var count = 1
        if rng.chance(0.30 + 0.45 * d) { count += 1 }
        if rng.chance(0.08 + 0.32 * d) { count += 1 }
        count = min(count, maxBlocked)
        var lanes = Array(0..<n)
        lanes.shuffle(using: &rng)
        let (lo, hi) = trafficSpeedRange()
        let rowSpeed = rng.range(lo, hi)
        var placed = 0
        for lane in lanes where placed < count {
            // keep spacing to anything already in this lane
            if laneBlocked(lane, near: z, margin: 12) { continue }
            let kind = pickKind()
            let jitter = rng.range(-4, 4)
            let car = TrafficCar(id: newID(), kind: kind, lane: lane, x: laneX(lane), z: z + jitter,
                                 speed: rowSpeed + rng.range(-1.2, 1.2), colorIndex: rng.int(8), targetLane: lane)
            traffic.append(car)
            placed += 1
        }
        // Fairness: make sure at least one lane is open around this z, else remove the last car.
        let open = (0..<n).filter { !laneBlocked($0, near: z, margin: 8) }
        if open.isEmpty, let last = traffic.indices.last { traffic.remove(at: last) }
    }

    private func spawnCoins(at z: Double) {
        let len = 5 + rng.int(5)
        let lane = freeLane(near: z + Double(len) * 2.5, preferred: rng.int(tuning.laneCount))
        var placed = 0
        for k in 0..<len {
            let cz = z + Double(k) * 5.0
            if laneBlocked(lane, near: cz, margin: 3.5) { continue }
            pickups.append(Pickup(id: newID(), kind: .coin, lane: lane, z: cz))
            placed += 1
        }
        coinRunZ = z + Double(len) * 5.0 + rng.range(30, 70)
    }

    private func maybeLaneChanges() {
        let d = difficulty
        guard d > 0.25 else { return }
        for i in traffic.indices where traffic[i].signal == 0 && !traffic[i].knocked && traffic[i].lane == traffic[i].targetLane {
            let relZ = traffic[i].z - stats.distance
            guard relZ > 60 && relZ < 160, rng.chance(0.0025 * d) else { continue }
            let dir = rng.chance(0.5) ? -1 : 1
            let t = traffic[i].lane + dir
            guard t >= 0 && t < tuning.laneCount, !laneBlocked(t, near: traffic[i].z, margin: 10) else { continue }
            traffic[i].targetLane = t
            traffic[i].signal = dir
            traffic[i].signalTimer = 1.4
        }
    }

    // MARK: - Test hooks
    public func debugInsertTraffic(lane: Int, z: Double, speed: Double, kind: TrafficKind = .sedan) -> Int {
        let id = newID()
        traffic.append(TrafficCar(id: id, kind: kind, lane: lane, x: laneX(lane), z: z, speed: speed, colorIndex: 0, targetLane: lane))
        return id
    }
    public func debugClearAhead() { traffic.removeAll(); pickups.removeAll(); spawnZ = stats.distance + 10_000; coinRunZ = spawnZ; powerZ = spawnZ }
    public func debugInsertPickup(_ kind: PickupKind, lane: Int, z: Double) { pickups.append(Pickup(id: newID(), kind: kind, lane: lane, z: z)) }
    public func debugSetNitro(_ v: Double) { nitroCharge = v }
    public func debugSetDistance(_ d: Double) { stats.distance = d }
}
