import SwiftUI
import SceneKit
import SpeedRushCore

struct SceneHost: UIViewRepresentable {
    let scene: SCNScene
    let pov: SCNNode
    var playing: Bool = true
    func makeUIView(context: Context) -> SCNView {
        let v = SCNView(frame: .zero)
        v.scene = scene
        v.pointOfView = pov
        v.backgroundColor = .black
        v.antialiasingMode = .multisampling4X
        v.preferredFramesPerSecond = UIScreen.main.maximumFramesPerSecond
        v.rendersContinuously = true
        v.isPlaying = true
        v.isJitteringEnabled = false
        v.allowsCameraControl = false
        return v
    }
    func updateUIView(_ uiView: SCNView, context: Context) {
        // freeze the 3D scene behind the results card: saves battery and lets the UI go idle
        // Behind the results card: keep drawing the last frame (never blank the view), but pause
        // particles/actions and drop to 15 fps so the GPU is nearly idle.
        let target = playing ? UIScreen.main.maximumFramesPerSecond : 15
        if uiView.preferredFramesPerSecond != target {
            uiView.scene?.isPaused = !playing
            uiView.preferredFramesPerSecond = target
        }
    }
}

struct RaceScreen: View {
    @EnvironmentObject var app: AppModel
    @StateObject private var game: GameController
    @State private var dragStart: CGPoint? = nil
    @State private var swiped = false

    init(app: AppModel) {
        let env = LaunchArgs.value("-env").flatMap(EnvironmentID.init(rawValue:))
        _game = StateObject(wrappedValue: GameController(app: app, environment: env, seed: LaunchArgs.uiTesting ? 12345 : nil))
    }

    var body: some View {
        ZStack {
            SceneHost(scene: game.renderer.scene, pov: game.renderer.cameraNode, playing: game.phase != .results)
                .ignoresSafeArea()
                .gesture(steering)
            if game.phase == .racing || game.phase == .crashed || game.phase == .paused {
                HUDView(game: game)
            }
            if game.showHint && game.phase == .racing { TutorialHint() }
            if game.phase == .paused { PauseOverlay(game: game) }
            if game.phase == .results { ResultsView(game: game) }
        }
        .onAppear(perform: begin)
        .onDisappear { game.stop() }
        .statusBarHidden()
    }

    private var steering: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                if dragStart == nil { dragStart = v.startLocation; swiped = false }
                guard !swiped else { return }
                let dx = v.translation.width, dy = v.translation.height
                if abs(dx) > 22 && abs(dx) > abs(dy) {
                    swiped = true
                    let dir = dx > 0 ? 1 : -1
                    game.swipe(Lang.isArabic ? dir : dir)
                } else if dy < -34 && abs(dy) > abs(dx) * 1.2 {
                    swiped = true
                    game.nitro()
                }
            }
            .onEnded { _ in dragStart = nil; swiped = false }
    }

    private func begin() {
        let mode = LaunchArgs.value("-screen") ?? "home"
        guard LaunchArgs.uiTesting, ["race", "nitro", "crash"].contains(mode), !app.uiRaceFixtureUsed else { game.start(); return }
        app.uiRaceFixtureUsed = true
        switch mode {
        case "nitro":
            game.simulate(seconds: 26, nitroAt: 24.6)
            game.phase = .racing
            game.showHint = false
        case "crash":
            game.simulate(seconds: 30)
            let s = game.sim
            if s.state != .crashed {
                s.debugClearAhead()
                _ = s.debugInsertTraffic(lane: s.playerLane, z: s.stats.distance + 12, speed: 8, kind: .truck)
                for _ in 0..<240 { let ev = s.step(1.0 / 60); if s.state == .crashed { game.renderer.update(sim: s, dt: 1.0 / 60, events: ev); break } }
            }
            game.finalize()
            game.phase = .results
        default:
            game.simulate(seconds: 18)
            game.phase = .racing
            game.showHint = false
        }
    }
}

struct TutorialHint: View {
    @State private var pulse = false
    var body: some View {
        VStack(spacing: 10) {
            Spacer()
            HStack(spacing: 26) {
                Image(systemName: "arrow.left").font(.system(size: 30, weight: .heavy))
                Image(systemName: "hand.point.up.left.fill").font(.system(size: 44)).offset(x: pulse ? 26 : -26)
                Image(systemName: "arrow.right").font(.system(size: 30, weight: .heavy))
            }
            Text(L("hint.swipe", "Swipe to change lanes")).font(Theme.title(20))
            Text(L("hint.nitro", "Swipe up for nitro")).font(Theme.body(15)).foregroundStyle(Theme.sub)
            Spacer().frame(height: 170)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.6), radius: 6)
        .allowsHitTesting(false)
        .onAppear { if !LaunchArgs.uiTesting { withAnimation(.easeInOut(duration: 0.8).repeatForever()) { pulse = true } } }
    }
}

struct HUDView: View {
    @ObservedObject var game: GameController
    var body: some View {
        let h = game.hud
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                Button { game.pause() } label: {
                    Image(systemName: "pause.fill").font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 46, height: 46).background(Circle().fill(.black.opacity(0.45)))
                        .overlay(Circle().stroke(.white.opacity(0.15)))
                }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("pause")
                Spacer()
                VStack(spacing: 2) {
                    Text(Fmt.int(h.score)).font(Theme.digits(38)).foregroundStyle(.white)
                        .contentTransition(.numericText())
                    HStack(spacing: 10) {
                        Label(Fmt.metres(h.distance), systemImage: "flag.checkered").font(Theme.body(14))
                        if h.multiplier > 1.01 {
                            Text("x" + String(format: "%.2g", h.multiplier)).font(Theme.digits(15)).foregroundStyle(Theme.gold)
                        }
                    }
                    .foregroundStyle(.white.opacity(0.85))
                }
                .padding(.horizontal, 16).padding(.vertical, 6)
                .background(Capsule().fill(.black.opacity(0.35)))
                Spacer()
                HStack(spacing: 5) {
                    CoinIcon(size: 18)
                    Text(Fmt.int(h.coins)).font(Theme.digits(18)).foregroundStyle(.white)
                }
                .padding(.horizontal, 12).frame(height: 46)
                .background(Capsule().fill(.black.opacity(0.45)))
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)
            if let b = game.envBanner {
                Text(b.uppercased()).font(Theme.display(26)).foregroundStyle(.white)
                    .padding(.horizontal, 22).padding(.vertical, 8)
                    .background(Capsule().fill(Theme.rushGradient))
                    .shadow(color: Theme.rush.opacity(0.5), radius: 14)
                    .padding(.top, 14)
                    .transition(.scale.combined(with: .opacity))
            }
            Spacer()
            VStack(spacing: 4) {
                ForEach(game.callouts) { c in
                    Text(c.text).font(Theme.display(30)).foregroundStyle(c.color)
                        .shadow(color: .black.opacity(0.7), radius: 6)
                        .transition(.asymmetric(insertion: .scale(scale: 1.6).combined(with: .opacity), removal: .opacity))
                }
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: game.callouts)
            Spacer()
            HStack(alignment: .bottom) {
                NitroGauge(value: h.nitro, active: h.nitroActive) { game.nitro() }
                Spacer()
                if h.shield > 0 {
                    VStack(spacing: 2) {
                        Image(systemName: "shield.lefthalf.filled").font(.system(size: 22, weight: .bold)).foregroundStyle(Theme.good)
                        Text(String(format: "%.0fs", h.shield)).font(Theme.digits(14)).foregroundStyle(.white)
                    }
                    .padding(10).background(Circle().fill(.black.opacity(0.4)))
                }
                Spacer()
                Speedometer(kmh: h.speedKmh, nitro: h.nitroActive)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
        .animation(.easeOut(duration: 0.25), value: game.envBanner)
    }
}

struct NitroGauge: View {
    let value: Double
    let active: Bool
    let fire: () -> Void
    var body: some View {
        Button(action: fire) {
            ZStack {
                Circle().fill(.black.opacity(0.5))
                Circle().trim(from: 0, to: value).stroke(AngularGradient(colors: [Theme.gem.opacity(0.6), Theme.gem, .white], center: .center), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90)).padding(6)
                VStack(spacing: 0) {
                    Image(systemName: "flame.fill").font(.system(size: 24, weight: .bold))
                        .foregroundStyle(active ? .white : (value >= 0.2 ? Theme.gem : .gray))
                    Text(L("hud.nitro", "NITRO")).font(Theme.title(10)).foregroundStyle(.white.opacity(0.8))
                }
            }
            .frame(width: 84, height: 84)
            .shadow(color: active ? Theme.gem.opacity(0.9) : .clear, radius: 16)
            .scaleEffect(active ? 1.08 : 1)
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("nitro")
    }
}

struct Speedometer: View {
    let kmh: Int
    let nitro: Bool
    var body: some View {
        let frac = min(1, Double(kmh) / 340)
        ZStack {
            Circle().fill(.black.opacity(0.5))
            Circle().trim(from: 0, to: 0.75).stroke(.white.opacity(0.12), style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(135)).padding(8)
            Circle().trim(from: 0, to: 0.75 * frac).stroke(nitro ? Theme.gem : Theme.rush, style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(135)).padding(8)
            VStack(spacing: -4) {
                Text("\(kmh)").font(Theme.digits(30)).foregroundStyle(.white)
                Text("KM/H").font(Theme.title(10)).foregroundStyle(.white.opacity(0.7))
            }
        }
        .frame(width: 104, height: 104)
        .environment(\.layoutDirection, .leftToRight)
    }
}

struct PauseOverlay: View {
    @EnvironmentObject var app: AppModel
    @ObservedObject var game: GameController
    var body: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 14) {
                Text(L("pause.title", "PAUSED")).font(Theme.display(40)).foregroundStyle(.white)
                BigButton(title: L("pause.resume", "Resume"), icon: "play.fill") { game.resume() }
                    .accessibilityIdentifier("resume")
                SecondaryButton(title: L("pause.home", "Quit to Garage"), icon: "house.fill") {
                    game.stop(); app.go(.home)
                }
            }
            .padding(28).frame(maxWidth: 340)
        }
    }
}
