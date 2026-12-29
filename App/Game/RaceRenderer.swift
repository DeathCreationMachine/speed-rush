import SceneKit
import UIKit
import SpeedRushCore

/// Turns the RunSimulation into a living SceneKit highway. Runs on the main thread from a display link.
@MainActor
final class RaceRenderer {
    let scene = SCNScene()
    let cameraNode = SCNNode()
    private let world = SCNNode()
    private let sun = SCNNode()
    private let ambient = SCNNode()
    private var road = SCNNode()
    private var groundL = SCNNode(), groundR = SCNNode(), water = SCNNode()
    private var railL = SCNNode(), railR = SCNNode()
    private(set) var player = SCNNode()
    private var playerBody = SCNNode()
    private var trafficNodes: [Int: SCNNode] = [:]
    private var trafficPool: [TrafficKind: [SCNNode]] = [:]
    private var pickupNodes: [Int: SCNNode] = [:]
    private var coinPool: [SCNNode] = []
    private var props: [(z: Double, node: SCNNode, model: String)] = []
    private var propPool: [String: [SCNNode]] = [:]
    private var nextPropZ: [Double] = [10, 10]          // left, right (in distance units)
    private var nextLightZ: Double = 0
    private var style: EnvironmentStyle
    private var currentEnv: EnvironmentID
    private var flames: [SCNParticleSystem] = []
    private var trails: [SCNParticleSystem] = []
    private var wind: SCNParticleSystem!
    private var weather: SCNParticleSystem?
    private var shieldNode = SCNNode()
    private var shake: Float = 0
    private var crashTime: Double = -1
    private var lastDistance = 0.0
    private var bank: Float = 0
    let car: CarSpec
    private let loadout: Loadout
    private let roadWidth: Float
    private let tuning: Tuning

    init(car: CarSpec, loadout: Loadout, environment: EnvironmentID, tuning: Tuning) {
        self.car = car
        self.loadout = loadout
        self.tuning = tuning
        self.currentEnv = environment
        self.startEnv = environment
        self.style = EnvironmentStyle.of(environment)
        roadWidth = Float(Double(tuning.laneCount) * tuning.laneWidth + 3.0)
        scene.rootNode.addChildNode(world)
        buildCamera()
        buildLights()
        buildRoad()
        buildPlayer()
        buildParticles()
        applyStyle(style, animated: false)
        prewarmPools()
    }

    // MARK: - Build
    private func buildCamera() {
        let cam = SCNCamera()
        cam.fieldOfView = 58
        cam.zNear = 0.3
        cam.zFar = 900
        cam.wantsDepthOfField = false
        #if !targetEnvironment(simulator)
        if !LaunchArgs.uiTesting {
            cam.wantsHDR = true
            cam.wantsExposureAdaptation = false
            cam.bloomIntensity = 0.35
            cam.bloomThreshold = 0.92
            cam.bloomBlurRadius = 6
        }
        #endif
        cam.vignettingIntensity = 0.35
        cam.vignettingPower = 0.6
        cameraNode.camera = cam
        cameraNode.position = SCNVector3(0, 3.3, 8)
        scene.rootNode.addChildNode(cameraNode)
    }

    private func buildLights() {
        let l = SCNLight()
        l.type = .directional
        l.castsShadow = true
        l.shadowMode = .forward
        l.shadowMapSize = CGSize(width: 2048, height: 2048)
        l.automaticallyAdjustsShadowProjection = true
        l.maximumShadowDistance = 70
        l.shadowCascadeCount = 2
        l.shadowRadius = 3
        l.shadowSampleCount = 8
        l.shadowColor = UIColor(white: 0, alpha: 0.55)
        sun.light = l
        scene.rootNode.addChildNode(sun)
        let a = SCNLight()
        a.type = .ambient
        ambient.light = a
        scene.rootNode.addChildNode(ambient)
    }

    private func plane(_ w: CGFloat, _ h: CGFloat, _ m: SCNMaterial) -> SCNNode {
        let p = SCNPlane(width: w, height: h)
        p.materials = [m]
        let n = SCNNode(geometry: p)
        n.eulerAngles.x = -.pi / 2
        n.castsShadow = false
        return n
    }

    private func buildRoad() {
        let rm = SCNMaterial(); rm.lightingModel = .physicallyBased
        rm.diffuse.wrapS = .repeat; rm.diffuse.wrapT = .repeat
        rm.diffuse.contentsTransform = SCNMatrix4MakeScale(1, 800 / 24, 1)
        road = plane(CGFloat(roadWidth), 800, rm)
        world.addChildNode(road)
        for side in [-1, 1] {
            let gm = SCNMaterial(); gm.lightingModel = .physicallyBased
            gm.diffuse.wrapS = .repeat; gm.diffuse.wrapT = .repeat
            gm.diffuse.contentsTransform = SCNMatrix4MakeScale(400 / 24, 800 / 24, 1)
            gm.roughness.contents = 0.95
            let g = plane(400, 800, gm)
            g.position.y = -0.04
            world.addChildNode(g)
            if side < 0 { groundL = g } else { groundR = g }
            let rail = SCNBox(width: 0.14, height: 0.34, length: 800, chamferRadius: 0.03)
            let railM = SCNMaterial(); railM.lightingModel = .physicallyBased
            railM.diffuse.contents = Textures.rail
            railM.diffuse.wrapS = .repeat; railM.diffuse.wrapT = .repeat
            railM.diffuse.contentsTransform = SCNMatrix4MakeScale(1, 100, 1)
            railM.metalness.contents = 0.85; railM.roughness.contents = 0.35
            rail.materials = [railM]
            let rn = SCNNode(geometry: rail)
            rn.castsShadow = false
            rn.position = SCNVector3(Float(side) * (roadWidth / 2 + 0.25), 0.62, 0)
            // posts
            let post = SCNBox(width: 0.1, height: 0.7, length: 800, chamferRadius: 0)
            let pm = SCNMaterial(); pm.diffuse.contents = UIColor(white: 0.35, alpha: 1); pm.transparency = 0
            post.materials = [pm]
            world.addChildNode(rn)
            if side < 0 { railL = rn } else { railR = rn }
        }
        let wm = SCNMaterial(); wm.lightingModel = .physicallyBased
        wm.diffuse.contents = UIColor(red: 0.05, green: 0.32, blue: 0.48, alpha: 1)
        wm.metalness.contents = 0.65; wm.roughness.contents = 0.08
        wm.emission.contents = UIColor(red: 0.0, green: 0.06, blue: 0.10, alpha: 1)
        water = plane(1200, 900, wm)
        water.position.y = -0.3
        world.addChildNode(water)
    }

    private func buildPlayer() {
        player = ModelLibrary.shared.playerCar(car, loadout: loadout)
        playerBody = player
        world.addChildNode(player)
        // shield bubble
        let sph = SCNSphere(radius: 3.0)
        sph.segmentCount = 48
        let sm = SCNMaterial(); sm.lightingModel = .constant
        sm.diffuse.contents = UIColor.clear
        sm.emission.contents = UIColor(red: 0.2, green: 0.8, blue: 1.0, alpha: 1)
        sm.transparent.contents = UIColor(white: 1, alpha: 0.0)
        sm.shaderModifiers = [.fragment: """
        float f = pow(1.0 - abs(dot(normalize(_surface.normal), normalize(_surface.view))), 2.6);
        _output.color = float4(0.25, 0.85, 1.0, 1.0) * f * 0.9;
        """]
        sm.blendMode = .add
        sm.writesToDepthBuffer = false
        sm.isDoubleSided = false
        sph.materials = [sm]
        shieldNode = SCNNode(geometry: sph)
        shieldNode.scale = SCNVector3(0.85, 0.55, 1.15)
        shieldNode.position = SCNVector3(0, 0.7, 0)
        shieldNode.opacity = 0
        shieldNode.castsShadow = false
        player.addChildNode(shieldNode)
    }

    private func makeFlame(color: UIColor) -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.particleImage = Textures.particle
        p.birthRate = 0
        p.emissionDuration = 1
        p.loops = true
        p.particleLifeSpan = 0.14
        p.particleLifeSpanVariation = 0.05
        p.particleVelocity = 14
        p.particleVelocityVariation = 4
        p.emittingDirection = SCNVector3(0, 0.05, 1)
        p.spreadingAngle = 8
        p.particleSize = 0.34
        p.particleSizeVariation = 0.1
        p.particleColor = color
        p.blendMode = .additive
        p.isAffectedByGravity = false
        p.isLightingEnabled = false
        p.stretchFactor = 0.035
        let sizeCurve = CAKeyframeAnimation(); sizeCurve.values = [1.0, 0.0]; sizeCurve.keyTimes = [0, 1]
        p.propertyControllers = [.size: SCNParticlePropertyController(animation: sizeCurve)]
        p.isLocal = false
        return p
    }

    private func buildParticles() {
        let flameColor = ModelLibrary.color(Catalog.cosmetic(loadout.nitroFlame)?.color ?? [0.3, 0.6, 1])
        let a = ModelLibrary.shared.anchors[car.id]
        let rearZ = Float((a?["length"] ?? 4.5) / 2)
        for x in [-0.22, 0.22] {
            let n = SCNNode(); n.position = SCNVector3(Float(x), 0.24, rearZ)
            let f = makeFlame(color: flameColor)
            n.addParticleSystem(f)
            player.addChildNode(n)
            flames.append(f)
        }
        // light trails from the tail lights (cosmetic)
        let trail = Catalog.cosmetic(loadout.trail)
        for x in [-0.72, 0.72] {
            let n = SCNNode(); n.position = SCNVector3(Float(x), 0.62, rearZ - 0.05)
            let t = SCNParticleSystem()
            t.particleImage = Textures.particle
            t.birthRate = loadout.trail == "trail_none" ? 0 : 260
            t.particleLifeSpan = 0.32
            t.particleVelocity = 0
            t.particleSize = 0.11
            t.particleColor = ModelLibrary.color(trail?.color ?? [1, 0.1, 0.1])
            if let c2 = trail?.color2 { t.particleColorVariation = SCNVector4(0.3, 0.2, 0.2, 0); _ = c2 }
            t.blendMode = .additive
            t.isLightingEnabled = false
            t.isLocal = false
            let fade = CAKeyframeAnimation(); fade.values = [1.0, 0.0]; fade.keyTimes = [0, 1]
            t.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
            n.addParticleSystem(t)
            player.addChildNode(n)
            trails.append(t)
        }
        // wind streaks in front of the camera
        let w = SCNParticleSystem()
        w.particleImage = Textures.spark
        w.birthRate = 0
        w.particleLifeSpan = 0.5
        w.particleVelocity = 60
        w.emittingDirection = SCNVector3(0, 0, 1)
        w.spreadingAngle = 2
        w.particleSize = 0.03
        w.stretchFactor = 0.06
        w.particleColor = UIColor(white: 1, alpha: 0.35)
        w.blendMode = .additive
        w.isLightingEnabled = false
        w.emitterShape = SCNBox(width: 14, height: 6, length: 2, chamferRadius: 0)
        w.birthLocation = .volume
        w.isLocal = true
        let wn = SCNNode(); wn.position = SCNVector3(0, 0, -30)
        wn.addParticleSystem(w)
        cameraNode.addChildNode(wn)
        wind = w
    }

    private func prewarmPools() {
        for k in TrafficKind.allCases { _ = ModelLibrary.shared.prototype(ModelLibrary.trafficModels[k] ?? "") }
        for _ in 0..<30 { coinPool.append(makeCoin()) }
    }

    // MARK: - Style
    func applyStyle(_ s: EnvironmentStyle, animated: Bool) {
        style = s
        let sky = Textures.sky(top: s.skyTop, horizon: s.skyHorizon, bottom: s.skyBottom, sun: s.sunGlow, stars: s.neon,
                               far: s.far, farHaze: s.farHaze, jagged: s.farJagged, skyline: s.skyline)
        scene.background.contents = sky
        scene.lightingEnvironment.contents = sky
        SCNTransaction.begin()
        SCNTransaction.animationDuration = animated ? 1.6 : 0
        scene.lightingEnvironment.intensity = s.envIntensity
        scene.fogColor = s.fogColor
        scene.fogStartDistance = s.fogStart
        scene.fogEndDistance = s.fogEnd
        scene.fogDensityExponent = 1.4
        sun.light?.color = s.sunColor
        sun.light?.intensity = s.sunIntensity
        ambient.light?.color = s.ambient
        ambient.light?.intensity = s.ambientIntensity
        SCNTransaction.commit()
        sun.eulerAngles = SCNVector3(s.sunAngle.0, s.sunAngle.1, 0)
        if let rm = road.geometry?.firstMaterial {
            rm.diffuse.contents = Textures.road(lanes: tuning.laneCount, wet: s.roadWet, tint: s.roadTint, lineColor: s.lineColor)
            rm.roughness.contents = s.roadRoughness
            rm.metalness.contents = s.roadWet ? 0.35 : 0.0
        }
        let gtex = Textures.ground(base: s.groundBase, speck: s.groundSpeck)
        groundL.geometry?.firstMaterial?.diffuse.contents = gtex
        groundR.geometry?.firstMaterial?.diffuse.contents = gtex
        water.isHidden = !s.water
        // weather
        weather?.reset()
        cameraNode.childNode(withName: "weather", recursively: false)?.removeFromParentNode()
        if let w = makeWeather(s.weather) {
            let n = SCNNode(); n.name = "weather"; n.position = SCNVector3(0, 6, -18)
            n.addParticleSystem(w)
            cameraNode.addChildNode(n)
            weather = w
        } else { weather = nil }
    }

    private func makeWeather(_ w: Weather) -> SCNParticleSystem? {
        let p = SCNParticleSystem()
        p.particleImage = Textures.spark
        p.isLightingEnabled = false
        p.blendMode = .alpha
        p.emitterShape = SCNBox(width: 30, height: 1, length: 40, chamferRadius: 0)
        p.birthLocation = .volume
        p.isLocal = true
        switch w {
        case .rain:
            p.birthRate = 900; p.particleLifeSpan = 0.6; p.particleVelocity = 28; p.emittingDirection = SCNVector3(0, -1, 0.35)
            p.particleSize = 0.025; p.stretchFactor = 0.05; p.particleColor = UIColor(red: 0.7, green: 0.8, blue: 1, alpha: 0.45)
        case .dust:
            p.particleImage = Textures.particle
            p.birthRate = 60; p.particleLifeSpan = 2.5; p.particleVelocity = 3; p.emittingDirection = SCNVector3(1, -0.1, 0.5)
            p.particleSize = 0.12; p.particleColor = UIColor(red: 0.95, green: 0.8, blue: 0.6, alpha: 0.25)
        case .mist:
            p.particleImage = Textures.particle
            p.birthRate = 12; p.particleLifeSpan = 4; p.particleVelocity = 1; p.particleSize = 3.5
            p.particleColor = UIColor(white: 1, alpha: 0.10)
        default: return nil
        }
        return p
    }

    // MARK: - Props
    private func propNode(_ model: String) -> SCNNode {
        if var pool = propPool[model], let n = pool.popLast() { propPool[model] = pool; return n }
        if model == "neon_tower" || model == "neon_block" { return makeNeonBuilding(tall: model == "neon_tower") }
        if model == "street_light" { return makeStreetLight() }
        let wrapper = SCNNode()
        let proto = ModelLibrary.shared.instance(model)
        wrapper.addChildNode(proto)
        wrapper.name = model
        return wrapper
    }

    private func recycle(_ n: SCNNode, model: String) {
        n.removeFromParentNode()
        propPool[model, default: []].append(n)
    }

    private func makeNeonBuilding(tall: Bool) -> SCNNode {
        let n = SCNNode(); n.name = tall ? "neon_tower" : "neon_block"
        let h: CGFloat = 1, w: CGFloat = tall ? 0.32 : 0.6
        let box = SCNBox(width: w, height: h, length: w, chamferRadius: 0)
        let palette: [UIColor] = [UIColor(red: 1, green: 0.3, blue: 0.8, alpha: 1), UIColor(red: 0.3, green: 0.9, blue: 1, alpha: 1), UIColor(red: 1, green: 0.75, blue: 0.3, alpha: 1)]
        let lit = palette[Int.random(in: 0..<palette.count)]
        let m = SCNMaterial(); m.lightingModel = .physicallyBased
        let tex = Textures.windows(lit: lit, base: UIColor(red: 0.05, green: 0.05, blue: 0.08, alpha: 1), seed: UInt64.random(in: 1...999))
        m.diffuse.contents = UIColor(white: 0.04, alpha: 1)
        m.emission.contents = tex
        m.emission.wrapS = .repeat; m.emission.wrapT = .repeat
        m.emission.contentsTransform = SCNMatrix4MakeScale(1, tall ? 4 : 2, 1)
        m.metalness.contents = 0.6; m.roughness.contents = 0.3
        box.materials = [m]
        let b = SCNNode(geometry: box); b.position.y = Float(h / 2); b.castsShadow = false
        n.addChildNode(b)
        // neon edge strip on top
        let strip = SCNBox(width: w * 1.02, height: 0.015, length: w * 1.02, chamferRadius: 0)
        let sm = SCNMaterial(); sm.lightingModel = .constant; sm.diffuse.contents = lit; sm.emission.contents = lit
        strip.materials = [sm]
        let s = SCNNode(geometry: strip); s.position.y = Float(h) - 0.01
        n.addChildNode(s)
        let s2 = SCNNode(geometry: strip); s2.position.y = Float(h) * 0.55
        n.addChildNode(s2)
        return n
    }

    private func makeStreetLight() -> SCNNode {
        let n = SCNNode(); n.name = "street_light"
        let pole = SCNCylinder(radius: 0.09, height: 9)
        let pm = SCNMaterial(); pm.lightingModel = .physicallyBased; pm.diffuse.contents = UIColor(white: 0.45, alpha: 1); pm.metalness.contents = 0.8; pm.roughness.contents = 0.35
        pole.materials = [pm]
        let pn = SCNNode(geometry: pole); pn.position.y = 4.5; pn.castsShadow = false
        n.addChildNode(pn)
        let arm = SCNBox(width: 2.6, height: 0.12, length: 0.18, chamferRadius: 0.04); arm.materials = [pm]
        let an = SCNNode(geometry: arm); an.position = SCNVector3(-1.2, 8.95, 0); an.castsShadow = false
        n.addChildNode(an)
        let lamp = SCNBox(width: 0.7, height: 0.1, length: 0.3, chamferRadius: 0.04)
        let lm = SCNMaterial(); lm.lightingModel = .constant; lm.emission.contents = UIColor(red: 1, green: 0.92, blue: 0.75, alpha: 1); lm.diffuse.contents = UIColor.white
        lamp.materials = [lm]
        let ln = SCNNode(geometry: lamp); ln.position = SCNVector3(-2.3, 8.85, 0); ln.name = "lamp"
        n.addChildNode(ln)
        let glow = SCNPlane(width: 2.2, height: 2.2)
        let gm = SCNMaterial(); gm.lightingModel = .constant; gm.diffuse.contents = Textures.radialGlow; gm.blendMode = .add; gm.writesToDepthBuffer = false
        gm.multiply.contents = UIColor(red: 1, green: 0.85, blue: 0.6, alpha: 1)
        glow.materials = [gm]
        let gn = SCNNode(geometry: glow); gn.position = SCNVector3(-2.3, 8.7, 0); gn.name = "glow"
        gn.constraints = [SCNBillboardConstraint()]
        n.addChildNode(gn)
        return n
    }

    private func spawnProps(upTo horizon: Double) {
        for side in 0..<2 {
            while nextPropZ[side] < horizon {
                let z = nextPropZ[side]
                let env = Environments.environment(start: startEnv, distance: z)
                let st = EnvironmentStyle.of(env)
                let rule = pick(st.props)
                let n = propNode(rule.model)
                let h = Double.random(in: rule.height)
                // normalise by the model's own height
                let base = modelHeight(rule.model)
                let sc = Float(h / max(0.1, base))
                n.scale = SCNVector3(sc, sc, sc)
                let off = Double.random(in: rule.offset)
                let x = (Double(roadWidth) / 2 + 1.2 + off) * (side == 0 ? -1 : 1)
                if st.water && side == 1 && off > 6 { nextPropZ[side] += rule.spacing; continue }
                n.position = SCNVector3(Float(x), 0, Float(-z))
                n.eulerAngles.y = Float.random(in: 0...(2 * .pi))
                if rule.model.hasPrefix("prop_sky") || rule.model.hasPrefix("prop_bld") || rule.model.hasPrefix("neon") {
                    n.eulerAngles.y = side == 0 ? .pi / 2 : -.pi / 2
                }
                world.addChildNode(n)
                props.append((z: z, node: n, model: rule.model))
                nextPropZ[side] += rule.spacing * Double.random(in: 0.7...1.3)
            }
        }
        while nextLightZ < horizon {
            let env = Environments.environment(start: startEnv, distance: nextLightZ)
            if EnvironmentStyle.of(env).streetLights {
                for side in [-1.0, 1.0] {
                    let n = propNode("street_light")
                    n.position = SCNVector3(Float(side * (Double(roadWidth) / 2 + 0.9)), 0, Float(-nextLightZ))
                    n.eulerAngles.y = side < 0 ? .pi : 0
                    n.childNode(withName: "glow", recursively: false)?.isHidden = !EnvironmentStyle.of(env).neon
                    world.addChildNode(n)
                    props.append((z: nextLightZ, node: n, model: "street_light"))
                }
            }
            nextLightZ += 42
        }
    }

    private var heightCache: [String: Double] = [:]
    private func modelHeight(_ model: String) -> Double {
        if model.hasPrefix("neon") || model == "street_light" { return 1 }
        if let h = heightCache[model] { return h }
        let (mn, mx) = ModelLibrary.shared.prototype(model).boundingBox
        let h = Double(mx.y - mn.y)
        heightCache[model] = h
        return h
    }

    private func pick(_ rules: [PropRule]) -> PropRule {
        let total = rules.reduce(0) { $0 + $1.weight }
        var r = Double.random(in: 0..<total)
        for rule in rules { r -= rule.weight; if r < 0 { return rule } }
        return rules[0]
    }

    private var startEnv: EnvironmentID = .coastal
    func setStartEnvironment(_ e: EnvironmentID) { startEnv = e }

    // MARK: - Pickups
    private func makeCoin() -> SCNNode {
        let n = SCNNode(); n.name = "coin"
        let disc = SCNCylinder(radius: 0.42, height: 0.1)
        let m = SCNMaterial(); m.lightingModel = .physicallyBased
        m.diffuse.contents = UIColor(red: 1.0, green: 0.76, blue: 0.2, alpha: 1); m.metalness.contents = 1.0; m.roughness.contents = 0.22
        m.emission.contents = UIColor(red: 0.35, green: 0.22, blue: 0.0, alpha: 1)
        disc.materials = [m]
        let rim = SCNTorus(ringRadius: 0.42, pipeRadius: 0.06); rim.materials = [m]
        let d = SCNNode(geometry: disc); d.eulerAngles.x = .pi / 2
        let r = SCNNode(geometry: rim); r.eulerAngles.x = .pi / 2
        let inner = SCNCylinder(radius: 0.22, height: 0.12)
        let im = SCNMaterial(); im.lightingModel = .physicallyBased; im.diffuse.contents = UIColor(red: 1, green: 0.88, blue: 0.45, alpha: 1); im.metalness.contents = 1; im.roughness.contents = 0.12
        inner.materials = [im]
        let i = SCNNode(geometry: inner); i.eulerAngles.x = .pi / 2
        let spin = SCNNode(); spin.addChildNode(d); spin.addChildNode(r); spin.addChildNode(i)
        spin.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 1.2)))
        spin.position.y = 0.9
        n.addChildNode(spin)
        n.enumerateHierarchy { c, _ in c.castsShadow = false }
        return n
    }

    private func makePower(_ kind: PickupKind) -> SCNNode {
        let n = SCNNode(); n.name = kind == .nitro ? "nitro" : "shield"
        let color = kind == .nitro ? UIColor(red: 0.2, green: 0.6, blue: 1, alpha: 1) : UIColor(red: 0.3, green: 1, blue: 0.7, alpha: 1)
        let holder = SCNNode(); holder.position.y = 1.1
        if kind == .nitro {
            let can = SCNCapsule(capRadius: 0.32, height: 1.25)
            let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = UIColor(red: 0.08, green: 0.2, blue: 0.55, alpha: 1); m.metalness.contents = 0.9; m.roughness.contents = 0.2
            can.materials = [m]
            let cn = SCNNode(geometry: can); cn.eulerAngles.z = 0.35
            holder.addChildNode(cn)
            for y in [-0.25, 0.25] {
                let band = SCNTorus(ringRadius: 0.33, pipeRadius: 0.045)
                let bm = SCNMaterial(); bm.lightingModel = .constant; bm.emission.contents = color; bm.diffuse.contents = color
                band.materials = [bm]
                let b = SCNNode(geometry: band); b.position.y = Float(y); cn.addChildNode(b)
            }
        } else {
            for a in [0.0, Double.pi / 2] {
                let ring = SCNTorus(ringRadius: 0.55, pipeRadius: 0.05)
                let rm = SCNMaterial(); rm.lightingModel = .constant; rm.emission.contents = color; rm.diffuse.contents = color
                ring.materials = [rm]
                let r = SCNNode(geometry: ring); r.eulerAngles = SCNVector3(Float.pi / 2, Float(a), 0)
                holder.addChildNode(r)
            }
            let core = SCNSphere(radius: 0.3)
            let cm = SCNMaterial(); cm.lightingModel = .physicallyBased; cm.diffuse.contents = UIColor(red: 0.1, green: 0.5, blue: 0.4, alpha: 1); cm.metalness.contents = 0.6; cm.roughness.contents = 0.1
            cm.emission.contents = UIColor(red: 0.05, green: 0.4, blue: 0.3, alpha: 1)
            core.materials = [cm]
            holder.addChildNode(SCNNode(geometry: core))
        }
        let glow = SCNPlane(width: 2.6, height: 2.6)
        let gm = SCNMaterial(); gm.lightingModel = .constant; gm.diffuse.contents = Textures.radialGlow; gm.multiply.contents = color; gm.blendMode = .add; gm.writesToDepthBuffer = false
        glow.materials = [gm]
        let g = SCNNode(geometry: glow); g.constraints = [SCNBillboardConstraint()]
        holder.addChildNode(g)
        holder.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 2.2)))
        holder.runAction(.repeatForever(.sequence([.moveBy(x: 0, y: 0.25, z: 0, duration: 0.7), .moveBy(x: 0, y: -0.25, z: 0, duration: 0.7)])))
        n.addChildNode(holder)
        n.enumerateHierarchy { c, _ in c.castsShadow = false }
        return n
    }

    // MARK: - Per frame
    func update(sim: RunSimulation, dt: Double, events: [RunEvent]) {
        let d = sim.stats.distance
        let pz = Float(-d)
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        // world-fixed tiling: snap scrolling planes to whole texture periods
        let snap24 = Float((d / 24).rounded(.down) * 24)
        road.position = SCNVector3(0, 0, -snap24 - 300)
        groundL.position = SCNVector3(-(roadWidth / 2 + 200), -0.04, -snap24 - 300)
        groundR.position = SCNVector3(roadWidth / 2 + 200, -0.04, -snap24 - 300)
        water.position = SCNVector3(roadWidth / 2 + 640, -0.3, -snap24 - 300)
        railL.position.z = -snap24 - 300
        railR.position.z = -snap24 - 300
        // player
        let px = Float(sim.playerX)
        let lat = Float(sim.lateralVelocity)
        bank += ((-lat * 0.012) - bank) * Float(min(1, dt * 10))
        if sim.state != .crashed {
            player.position = SCNVector3(px, 0, pz)
            player.eulerAngles = SCNVector3(0, -lat * 0.018, bank)
        }
        // shield + ghost blink
        let shieldOn = sim.shieldTime > 0
        shieldNode.opacity = CGFloat(shieldOn ? (sim.shieldTime < 2 ? (Int(sim.shieldTime * 8) % 2 == 0 ? 0.3 : 1) : 1) : 0)
        player.opacity = sim.ghostTime > 0 ? (Int(sim.ghostTime * 10) % 2 == 0 ? 0.35 : 1) : 1
        // particles
        for f in flames { f.birthRate = sim.nitroActive ? 420 : 0 }
        let speedFrac = CGFloat(min(1, max(0, (sim.speed - 20) / 45)))
        wind.birthRate = sim.state == .running ? speedFrac * speedFrac * 120 + (sim.nitroActive ? 140 : 0) : 0
        // camera
        let fovTarget = 58 + Double(speedFrac) * 9 + (sim.nitroActive ? 7 : 0)
        if let cam = cameraNode.camera { cam.fieldOfView += (CGFloat(fovTarget) - cam.fieldOfView) * CGFloat(min(1, dt * 4)) }
        shake = max(0, shake - Float(dt) * 2.2)
        let sx = shake > 0 ? Float.random(in: -1...1) * shake * 0.35 : 0
        let sy = shake > 0 ? Float.random(in: -1...1) * shake * 0.25 : 0
        let camZ = sim.state == .crashed ? cameraNode.position.z : pz + 8.2
        let camTarget = SCNVector3(px * 0.55 + sx, 3.25 + sy, camZ)
        cameraNode.position = SCNVector3(cameraNode.position.x + (camTarget.x - cameraNode.position.x) * Float(min(1, dt * 6)), camTarget.y, camTarget.z)
        let look = SCNVector3(px * 0.8, 0.8, pz - 16)
        cameraNode.look(at: look, up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
        // sun follows for shadows
        sun.position = SCNVector3(px, 20, pz)
        // traffic
        var seen = Set<Int>()
        for c in sim.traffic {
            seen.insert(c.id)
            let node: SCNNode
            if let n = trafficNodes[c.id] { node = n } else {
                if var pool = trafficPool[c.kind], let n = pool.popLast() { trafficPool[c.kind] = pool; node = n; recolor(n, c) }
                else { node = ModelLibrary.shared.trafficCar(c.kind, colorIndex: c.colorIndex) }
                node.name = c.kind.rawValue
                node.opacity = 1
                node.eulerAngles = SCNVector3Zero
                world.addChildNode(node)
                trafficNodes[c.id] = node
            }
            node.position = SCNVector3(Float(c.x), c.knocked ? 0.3 + Float(c.knockSpin) * 0.4 : 0, Float(-c.z))
            if c.knocked { node.eulerAngles = SCNVector3(Float(c.knockSpin) * 0.6, Float(c.knockSpin), Float(c.knockSpin) * 0.8) }
            else { node.eulerAngles.y = Float(c.lane - c.targetLane) * 0.06 * (c.signal != 0 ? 1 : 0) }
        }
        for (id, n) in trafficNodes where !seen.contains(id) {
            n.removeFromParentNode()
            trafficNodes[id] = nil
            if let k = TrafficKind(rawValue: n.name ?? "") { trafficPool[k, default: []].append(n) }
        }
        // pickups
        var seenP = Set<Int>()
        for p in sim.pickups where !p.taken {
            seenP.insert(p.id)
            if pickupNodes[p.id] == nil {
                let n: SCNNode
                if p.kind == .coin { n = coinPool.popLast() ?? makeCoin() } else { n = makePower(p.kind) }
                n.opacity = 1; n.scale = SCNVector3(1, 1, 1)
                n.position = SCNVector3(Float(sim.laneX(p.lane)), 0, Float(-p.z))
                world.addChildNode(n)
                pickupNodes[p.id] = n
            }
        }
        for (id, n) in pickupNodes where !seenP.contains(id) {
            pickupNodes[id] = nil
            if n.name == "coin" {
                // pop animation then back to pool
                n.runAction(.sequence([.group([.scale(to: 1.8, duration: 0.15), .fadeOut(duration: 0.15), .moveBy(x: 0, y: 1.2, z: 0, duration: 0.15)]), .removeFromParentNode()])) { [weak self] in
                    Task { @MainActor in self?.coinPool.append(n) }
                }
            } else {
                n.runAction(.sequence([.group([.scale(to: 2.2, duration: 0.2), .fadeOut(duration: 0.2)]), .removeFromParentNode()]))
            }
        }
        // props
        spawnProps(upTo: d + 520)
        props.removeAll { item in
            if item.z < d - 25 { recycle(item.node, model: item.model); return true }
            return false
        }
        SCNTransaction.commit()
        for e in events { handle(e, sim: sim) }
        lastDistance = d
    }

    private func recolor(_ n: SCNNode, _ c: TrafficCar) {
        guard c.kind != .taxi else { return }
        let col = ModelLibrary.trafficPalette[c.colorIndex % ModelLibrary.trafficPalette.count]
        n.enumerateHierarchy { node, _ in node.geometry?.materials.forEach { m in if (m.name ?? "").lowercased().hasPrefix("paint") { m.diffuse.contents = col } } }
    }

    private func burst(at pos: SCNVector3, color: UIColor, count: CGFloat, speed: CGFloat, size: CGFloat, life: CGFloat, image: UIImage = Textures.particle) {
        let p = SCNParticleSystem()
        p.particleImage = image
        p.birthRate = count
        p.emissionDuration = 0.05
        p.loops = false
        p.particleLifeSpan = life
        p.particleLifeSpanVariation = life * 0.4
        p.particleVelocity = speed
        p.particleVelocityVariation = speed * 0.6
        p.spreadingAngle = 180
        p.particleSize = size
        p.particleColor = color
        p.blendMode = .additive
        p.isLightingEnabled = false
        p.stretchFactor = image === Textures.spark ? 0.05 : 0
        p.acceleration = SCNVector3(0, -6, 0)
        let fade = CAKeyframeAnimation(); fade.values = [1.0, 0.0]; fade.keyTimes = [0, 1]
        p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
        let n = SCNNode(); n.position = pos
        n.addParticleSystem(p)
        world.addChildNode(n)
        n.runAction(.sequence([.wait(duration: Double(life) * 2), .removeFromParentNode()]))
    }

    private func handle(_ e: RunEvent, sim: RunSimulation) {
        let pp = player.position
        switch e {
        case .coin:
            burst(at: SCNVector3(pp.x, 1.0, pp.z - 1.5), color: UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 1), count: 2000, speed: 4, size: 0.12, life: 0.35)
        case .nearMiss(_, let id):
            if let n = trafficNodes[id] {
                let side: Float = n.position.x > pp.x ? 1 : -1
                burst(at: SCNVector3(pp.x + side * 1.0, 0.6, pp.z), color: UIColor(red: 0.6, green: 0.9, blue: 1, alpha: 1), count: 3000, speed: 7, size: 0.05, life: 0.3, image: Textures.spark)
            }
            shake = max(shake, 0.25)
        case .nitroStart:
            shake = max(shake, 0.45)
        case .shieldHit(let id):
            if let n = trafficNodes[id] { burst(at: n.position, color: UIColor(red: 0.4, green: 1, blue: 0.9, alpha: 1), count: 5000, speed: 10, size: 0.08, life: 0.5, image: Textures.spark) }
            shake = max(shake, 0.8)
        case .crash:
            crashTime = sim.stats.duration
            shake = 1.3
            burst(at: SCNVector3(pp.x, 0.8, pp.z - 2), color: UIColor(red: 1, green: 0.7, blue: 0.3, alpha: 1), count: 9000, speed: 14, size: 0.07, life: 0.7, image: Textures.spark)
            burst(at: SCNVector3(pp.x, 1.0, pp.z - 2), color: UIColor(white: 0.5, alpha: 0.6), count: 1200, speed: 2, size: 1.6, life: 1.4)
            let spin = SCNAction.group([
                .rotateBy(x: 0.25, y: CGFloat.random(in: 0.6...1.2) * (Bool.random() ? 1 : -1), z: 0.35, duration: 0.6),
                .moveBy(x: CGFloat.random(in: -1.5...1.5), y: 0.4, z: -4, duration: 0.3)
            ])
            spin.timingMode = .easeOut
            player.runAction(.sequence([spin, .moveBy(x: 0, y: -0.4, z: -0.5, duration: 0.25)]))
        case .revive:
            player.removeAllActions()
            player.eulerAngles = SCNVector3Zero
            burst(at: SCNVector3(pp.x, 1, pp.z), color: UIColor(red: 0.5, green: 0.9, blue: 1, alpha: 1), count: 4000, speed: 6, size: 0.1, life: 0.6)
        case .environmentChanged(let env):
            currentEnv = env
            applyStyle(EnvironmentStyle.of(env), animated: true)
        default: break
        }
    }

    /// Pose used for screenshots / pause: keeps everything in place.
    func freezeCamera() {}
}
