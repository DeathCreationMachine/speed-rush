import SwiftUI
import SceneKit
import SpeedRushCore

/// Studio turntable used by Home and Garage: glossy floor, key/rim lights, slow spin, live loadout.
@MainActor
final class ShowcaseScene: ObservableObject {
    let scene = SCNScene()
    let camera = SCNNode()
    private let turntable = SCNNode()
    private var carNode: SCNNode?
    private var shownKey = ""
    private let glowLight = SCNNode()

    init() {
        scene.background.contents = UIColor(red: 0.035, green: 0.04, blue: 0.06, alpha: 1)
        scene.lightingEnvironment.contents = Textures.skyGradient(top: UIColor(white: 0.08, alpha: 1), horizon: UIColor(white: 0.85, alpha: 1),
                                                                  bottom: UIColor(white: 0.05, alpha: 1), sun: UIColor.white, sunY: 0.3, stars: false)
        scene.lightingEnvironment.intensity = 1.25
        let cam = SCNCamera()
        cam.fieldOfView = 30
        cam.zNear = 0.1; cam.zFar = 200
        cam.wantsHDR = false
        camera.camera = cam
        camera.position = SCNVector3(5.6, 2.3, 7.4)
        camera.look(at: SCNVector3(0, 0.55, 0))
        scene.rootNode.addChildNode(camera)

        // floor: dark reflective disc with radial spotlight pool
        let floor = SCNFloor()
        floor.reflectivity = 0.18
        floor.reflectionFalloffEnd = 3
        let fm = SCNMaterial()
        fm.lightingModel = .physicallyBased
        fm.diffuse.contents = UIColor(red: 0.06, green: 0.065, blue: 0.08, alpha: 1)
        fm.roughness.contents = 0.35
        fm.metalness.contents = 0.0
        floor.materials = [fm]
        scene.rootNode.addChildNode(SCNNode(geometry: floor))
        let pool = SCNNode(geometry: SCNPlane(width: 9, height: 9))
        pool.eulerAngles.x = -.pi / 2
        pool.position.y = 0.005
        let pm = SCNMaterial()
        pm.lightingModel = .constant
        pm.diffuse.contents = Textures.radial(size: 256, inner: UIColor(red: 1, green: 0.4, blue: 0.15, alpha: 0.28), outer: UIColor(white: 0, alpha: 0))
        pm.blendMode = .add
        pm.writesToDepthBuffer = false
        pool.geometry?.materials = [pm]
        scene.rootNode.addChildNode(pool)

        // lights
        let key = SCNLight(); key.type = .spot; key.intensity = 1700; key.spotOuterAngle = 70; key.spotInnerAngle = 30
        key.castsShadow = true; key.shadowMode = .deferred; key.shadowRadius = 6; key.shadowSampleCount = 8
        key.shadowColor = UIColor(white: 0, alpha: 0.75)
        let keyN = SCNNode(); keyN.light = key; keyN.position = SCNVector3(2.5, 8, 4); keyN.look(at: SCNVector3(0, 0, 0))
        scene.rootNode.addChildNode(keyN)
        let rim = SCNLight(); rim.type = .directional; rim.intensity = 900; rim.color = UIColor(red: 1, green: 0.55, blue: 0.3, alpha: 1)
        let rimN = SCNNode(); rimN.light = rim; rimN.position = SCNVector3(-4, 3, -6); rimN.look(at: SCNVector3(0, 0.5, 0))
        scene.rootNode.addChildNode(rimN)
        let fill = SCNLight(); fill.type = .directional; fill.intensity = 380; fill.color = UIColor(red: 0.5, green: 0.7, blue: 1, alpha: 1)
        let fillN = SCNNode(); fillN.light = fill; fillN.position = SCNVector3(-6, 2, 5); fillN.look(at: SCNVector3(0, 0.5, 0))
        scene.rootNode.addChildNode(fillN)
        let amb = SCNLight(); amb.type = .ambient; amb.intensity = 120
        let ambN = SCNNode(); ambN.light = amb
        scene.rootNode.addChildNode(ambN)

        scene.rootNode.addChildNode(turntable)
        turntable.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 22)))
        turntable.eulerAngles.y = -0.65
    }

    func show(_ car: CarSpec, loadout: Loadout, spinning: Bool = true) {
        let key = car.id + "|" + "\(loadout)"
        guard key != shownKey else { return }
        let replacingCar = carNode?.name != car.id
        shownKey = key
        if replacingCar {
            carNode?.removeFromParentNode()
            let n = ModelLibrary.shared.playerCar(car, loadout: loadout)
            n.name = car.id
            turntable.addChildNode(n)
            carNode = n
            if !LaunchArgs.uiTesting {
                n.opacity = 0
                n.scale = SCNVector3(0.92, 0.92, 0.92)
                n.runAction(.group([.fadeIn(duration: 0.25), .scale(to: 1, duration: 0.3)]))
            }
        } else if let n = carNode {
            ModelLibrary.shared.apply(loadout, car: car, to: n)
        }
        if spinning, turntable.action(forKey: "spin") == nil { }
    }

    func pause(_ paused: Bool) { turntable.isPaused = paused }

    /// Full-screen Home framing: pull the camera back so the whole car sits between the logo and the buttons.
    func useHomeFraming() {
        camera.position = SCNVector3(8.6, 3.1, 11.4)
        camera.look(at: SCNVector3(0, 0.75, 0))
    }
}

struct ShowcaseView: UIViewRepresentable {
    @ObservedObject var showcase: ShowcaseScene
    func makeUIView(context: Context) -> SCNView {
        let v = SCNView()
        v.scene = showcase.scene
        v.pointOfView = showcase.camera
        v.backgroundColor = .clear
        v.antialiasingMode = .multisampling4X
        v.preferredFramesPerSecond = 60
        v.rendersContinuously = true
        v.isPlaying = true
        v.allowsCameraControl = false
        return v
    }
    func updateUIView(_ uiView: SCNView, context: Context) {}
}
