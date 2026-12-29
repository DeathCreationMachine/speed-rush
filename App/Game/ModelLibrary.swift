import SceneKit
import UIKit
import SpeedRushCore

/// Loads the Blender-made USDZ models once, rebuilds their materials as tuned PBR by name,
/// and hands out cheap clones. All models are in metres, facing -Z, Y up.
@MainActor
final class ModelLibrary {
    static let shared = ModelLibrary()
    private var cache: [String: SCNNode] = [:]
    private(set) var anchors: [String: [String: Double]] = [:]

    private init() {
        if let url = Self.url("car_anchors", "json"), let data = try? Data(contentsOf: url),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: [String: Double]] { anchors = obj }
    }

    static func url(_ name: String, _ ext: String) -> URL? {
        Bundle.main.url(forResource: name, withExtension: ext) ?? Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Models")
    }

    func prototype(_ name: String) -> SCNNode {
        if let n = cache[name] { return n }
        let root = SCNNode()
        root.name = name
        if let url = Self.url(name, "usdz"), let scene = try? SCNScene(url: url, options: [.checkConsistency: false]) {
            for c in scene.rootNode.childNodes { root.addChildNode(c) }
        }
        Self.rebuildMaterials(root, isCar: name.hasPrefix("car_") || name.hasPrefix("spoiler_"))
        cache[name] = root
        return root
    }

    /// Shared-geometry clone (props, pickups).
    func instance(_ name: String) -> SCNNode { prototype(name).clone() }

    /// Deep copy with its own materials so paint can differ per car.
    func uniqueInstance(_ name: String) -> SCNNode {
        let n = prototype(name).clone()
        n.enumerateHierarchy { node, _ in
            if let g = node.geometry, let copy = g.copy() as? SCNGeometry {
                copy.materials = g.materials.map { ($0.copy() as? SCNMaterial) ?? $0 }
                node.geometry = copy
            }
        }
        return n
    }

    static func key(_ m: SCNMaterial) -> String {
        let n = (m.name ?? "")
        return n.split(separator: "/").last.map(String.init) ?? n
    }

    static func rebuildMaterials(_ root: SCNNode, isCar: Bool) {
        root.enumerateHierarchy { node, _ in
            node.castsShadow = isCar
            guard let g = node.geometry else { return }
            g.materials = g.materials.map { old in
                let m = SCNMaterial()
                m.name = key(old)
                m.lightingModel = .physicallyBased
                let k = key(old).lowercased()
                func pbr(_ c: UIColor, _ metal: CGFloat, _ rough: CGFloat) {
                    m.diffuse.contents = c; m.metalness.contents = metal; m.roughness.contents = rough
                }
                switch true {
                case k.hasPrefix("paint"):
                    pbr(UIColor(red: 0.8, green: 0.1, blue: 0.1, alpha: 1), 0.45, 0.28)
                    m.clearCoat.contents = 1.0
                    m.clearCoatRoughness.contents = 0.05
                case k.hasPrefix("glass"):
                    pbr(UIColor(white: 0.03, alpha: 1), 0.9, 0.06)
                case k.hasPrefix("trim"), k.hasPrefix("interior"):
                    pbr(UIColor(white: 0.035, alpha: 1), 0.0, 0.7)
                case k.hasPrefix("carbon"):
                    pbr(UIColor(white: 0.06, alpha: 1), 0.5, 0.35)
                case k.hasPrefix("chrome"):
                    pbr(UIColor(white: 0.9, alpha: 1), 1.0, 0.12)
                case k.hasPrefix("rim"):
                    pbr(UIColor(white: 0.62, alpha: 1), 1.0, 0.22)
                case k.hasPrefix("tire"):
                    pbr(UIColor(white: 0.04, alpha: 1), 0.0, 0.92)
                case k.hasPrefix("caliper"):
                    pbr(UIColor(red: 0.95, green: 0.55, blue: 0.05, alpha: 1), 0.3, 0.4)
                case k.hasPrefix("headlight"):
                    pbr(.white, 0, 0.1); m.emission.contents = UIColor(white: 0.95, alpha: 1)
                case k.hasPrefix("taillight"):
                    pbr(UIColor(red: 0.6, green: 0, blue: 0, alpha: 1), 0, 0.2); m.emission.contents = UIColor(red: 1, green: 0.05, blue: 0.05, alpha: 1)
                case k.hasPrefix("sign"):
                    pbr(UIColor(red: 1, green: 0.85, blue: 0.1, alpha: 1), 0, 0.4); m.emission.contents = UIColor(red: 0.5, green: 0.42, blue: 0.05, alpha: 1)
                case k.hasPrefix("box"):
                    pbr(UIColor(white: 0.86, alpha: 1), 0.1, 0.55)
                case k.hasPrefix("accent"):
                    pbr(UIColor(white: 0.08, alpha: 1), 0.3, 0.4)
                case k.contains("leafsgreen"), k.contains("grass"):
                    pbr(UIColor(red: 0.30, green: 0.55, blue: 0.20, alpha: 1), 0, 0.8)
                case k.contains("leafsdark"):
                    pbr(UIColor(red: 0.12, green: 0.32, blue: 0.18, alpha: 1), 0, 0.85)
                case k.contains("woodbarkdark"):
                    pbr(UIColor(red: 0.25, green: 0.17, blue: 0.11, alpha: 1), 0, 0.9)
                case k.contains("woodbark"):
                    pbr(UIColor(red: 0.45, green: 0.30, blue: 0.18, alpha: 1), 0, 0.9)
                case k.contains("dirt"):
                    pbr(UIColor(red: 0.55, green: 0.42, blue: 0.32, alpha: 1), 0, 0.95)
                default:
                    // textured Kenney props (colormap) keep their texture
                    m.diffuse.contents = old.diffuse.contents ?? UIColor(white: 0.7, alpha: 1)
                    m.metalness.contents = 0.0
                    m.roughness.contents = 0.75
                    m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat
                }
                m.isDoubleSided = false
                return m
            }
        }
    }

    // MARK: - Car appearance
    static let decalShader = """
    #pragma arguments
    float decalType;
    float3 decalColor;
    #pragma body
    float3 op = (scn_node.inverseModelViewTransform * float4(_surface.position, 1.0)).xyz;
    float m = 0.0;
    float ax = abs(op.x);
    if (decalType > 0.5 && decalType < 1.5) { m = step(0.13, ax) * step(ax, 0.27); }
    else if (decalType > 1.5 && decalType < 2.5) { m = step(ax, 0.20); }
    else if (decalType > 2.5 && decalType < 3.5) { m = step(0.80, ax) * step(0.34, op.y) * step(op.y, 0.48); }
    else if (decalType > 3.5) { m = step(op.z, -0.9) * step(0.55, op.y) * step(ax, 0.7); }
    _surface.diffuse.rgb = mix(_surface.diffuse.rgb, decalColor, m);
    """

    static func color(_ c: [Double]) -> UIColor {
        UIColor(red: c[0], green: c.count > 1 ? c[1] : 0, blue: c.count > 2 ? c[2] : 0, alpha: 1)
    }

    /// Builds a player car with its loadout applied (paint, rims, decal, spoiler, underglow).
    func playerCar(_ car: CarSpec, loadout: Loadout) -> SCNNode {
        let root = SCNNode()
        root.name = "player"
        let body = uniqueInstance(car.model)
        body.name = "body"
        root.addChildNode(body)
        apply(loadout, car: car, to: root)
        return root
    }

    func apply(_ loadout: Loadout, car: CarSpec, to root: SCNNode) {
        guard let body = root.childNode(withName: "body", recursively: false) else { return }
        let paint = Catalog.cosmetic(loadout.paint)
        let rim = Catalog.cosmetic(loadout.wheels)
        let decal = Catalog.cosmetic(loadout.decal)
        let decalType: Float = {
            switch loadout.decal { case "decal_stripes": 1; case "decal_center": 2; case "decal_flash": 3; case "decal_carbon": 4; default: 0 }
        }()
        body.enumerateHierarchy { node, _ in
            guard let g = node.geometry else { return }
            for m in g.materials {
                let k = (m.name ?? "").lowercased()
                if k.hasPrefix("paint"), let paint {
                    m.diffuse.contents = Self.color(paint.color)
                    let chameleon = paint.color2 != nil
                    m.metalness.contents = chameleon ? 0.85 : (paint.rarity == .premium || paint.rarity == .legendary ? 0.75 : 0.45)
                    m.roughness.contents = chameleon ? 0.18 : 0.28
                    if let c2 = paint.color2 {
                        // two-tone shift: fresnel-tinted emission gives a colour flip at glancing angles
                        m.shaderModifiers = [.surface: Self.decalShader + "\nfloat fres = pow(1.0 - saturate(dot(_surface.normal, _surface.view)), 2.0);\n_surface.diffuse.rgb = mix(_surface.diffuse.rgb, float3(\(c2[0]), \(c2[1]), \(c2[2])), fres);"]
                    } else {
                        m.shaderModifiers = [.surface: Self.decalShader]
                    }
                    m.setValue(NSNumber(value: decalType), forKey: "decalType")
                    let dc = decal.map { Self.color($0.color) } ?? .white
                    var r: CGFloat = 0, gg: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                    dc.getRed(&r, green: &gg, blue: &b, alpha: &a)
                    m.setValue(NSValue(scnVector3: SCNVector3(Float(r), Float(gg), Float(b))), forKey: "decalColor")
                }
                if k.hasPrefix("rim"), let rim {
                    m.diffuse.contents = Self.color(rim.color)
                    m.metalness.contents = loadout.wheels == "wheels_black" ? 0.4 : 1.0
                    m.roughness.contents = loadout.wheels == "wheels_chrome" ? 0.06 : 0.24
                }
            }
        }
        // spoiler
        root.childNode(withName: "spoiler", recursively: false)?.removeFromParentNode()
        if loadout.spoiler != "spoiler_none", let a = anchors[car.id] {
            let sp = uniqueInstance(loadout.spoiler)
            sp.name = "spoiler"
            sp.position = SCNVector3(0, Float(a["deck_z"] ?? 0.85), Float(-(a["rear_y"] ?? -2.0)))
            let w = Float((a["width"] ?? 1.95) / 1.95)
            sp.scale = SCNVector3(w, 1, 1)
            sp.enumerateHierarchy { n, _ in
                n.geometry?.materials.forEach { m in
                    if (m.name ?? "").lowercased().hasPrefix("paint"), let paint { m.diffuse.contents = Self.color(paint.color); m.metalness.contents = 0.45; m.roughness.contents = 0.28 }
                }
            }
            root.addChildNode(sp)
        }
        // underglow
        root.childNode(withName: "glow", recursively: false)?.removeFromParentNode()
        if let glow = Catalog.cosmetic(loadout.underglow), loadout.underglow != "glow_none" {
            let gnode = SCNNode()
            gnode.name = "glow"
            let plane = SCNPlane(width: 3.2, height: 6.0)
            let gm = SCNMaterial()
            gm.lightingModel = .constant
            gm.diffuse.contents = Textures.radialGlow
            gm.multiply.contents = Self.color(glow.color)
            gm.blendMode = .add
            gm.writesToDepthBuffer = false
            plane.materials = [gm]
            let pn = SCNNode(geometry: plane)
            pn.eulerAngles.x = -.pi / 2
            pn.position = SCNVector3(0, 0.03, 0)
            pn.castsShadow = false
            gnode.addChildNode(pn)
            let light = SCNLight()
            light.type = .omni
            light.color = Self.color(glow.color)
            light.intensity = 260
            light.attenuationStartDistance = 0.5
            light.attenuationEndDistance = 3.5
            let ln = SCNNode(); ln.light = light; ln.position = SCNVector3(0, 0.15, 0)
            gnode.addChildNode(ln)
            if glow.color2 != nil {
                let c2 = Self.color(glow.color2!)
                let pulse = SCNAction.customAction(duration: 1.6) { _, t in
                    let f = CGFloat(0.5 + 0.5 * sin(Double(t) / 1.6 * .pi * 2))
                    light.color = UIColor(red: f, green: 0.2, blue: 1 - f * 0.4, alpha: 1)
                    _ = c2
                }
                gnode.runAction(.repeatForever(pulse))
            }
            root.addChildNode(gnode)
        }
    }

    // MARK: - Traffic
    static let trafficModels: [TrafficKind: String] = [
        .sedan: "car_t_sedan", .taxi: "car_t_taxi", .suv: "car_t_suv", .van: "car_t_van",
        .truck: "car_t_truck", .bus: "car_t_bus", .sports: "car_strix"
    ]
    static let trafficPalette: [UIColor] = [
        UIColor(red: 0.75, green: 0.76, blue: 0.78, alpha: 1), UIColor(red: 0.12, green: 0.13, blue: 0.15, alpha: 1),
        UIColor(red: 0.62, green: 0.08, blue: 0.08, alpha: 1), UIColor(red: 0.10, green: 0.22, blue: 0.48, alpha: 1),
        UIColor(red: 0.93, green: 0.93, blue: 0.94, alpha: 1), UIColor(red: 0.20, green: 0.36, blue: 0.30, alpha: 1),
        UIColor(red: 0.45, green: 0.47, blue: 0.50, alpha: 1), UIColor(red: 0.80, green: 0.55, blue: 0.20, alpha: 1)
    ]

    func trafficCar(_ kind: TrafficKind, colorIndex: Int) -> SCNNode {
        let n = uniqueInstance(Self.trafficModels[kind] ?? "car_t_sedan")
        if kind != .taxi {
            let c = Self.trafficPalette[colorIndex % Self.trafficPalette.count]
            n.enumerateHierarchy { node, _ in
                node.geometry?.materials.forEach { m in if (m.name ?? "").lowercased().hasPrefix("paint") { m.diffuse.contents = c } }
            }
        }
        return n
    }
}
