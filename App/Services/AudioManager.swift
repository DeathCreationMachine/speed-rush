import AVFoundation

/// Music + SFX with independent volumes. Engine loop pitch follows speed. Respects the silent switch (ambient session).
@MainActor
final class AudioManager {
    static let shared = AudioManager()
    var musicVolume: Float = 0.7 { didSet { music?.volume = musicVolume * 0.55 } }
    var sfxVolume: Float = 0.9 { didSet { engine?.volume = sfxVolume * engineLevel } }
    private var music: AVAudioPlayer?
    private var musicName = ""
    private var engine: AVAudioPlayer?
    private var engineLevel: Float = 0.35
    private var pools: [String: [AVAudioPlayer]] = [:]
    private var poolIndex: [String: Int] = [:]
    private let sfxNames = ["coin", "nitro", "crash", "nearmiss", "tap", "reward", "shield", "whoosh", "unlock", "lane", "countdown"]

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        for n in sfxNames { pools[n] = (0..<4).compactMap { _ in Self.player(n) } }
        engine = Self.player("engine_loop")
        engine?.numberOfLoops = -1
        engine?.enableRate = true
        engine?.prepareToPlay()
    }

    private static func player(_ name: String) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav") ?? Bundle.main.url(forResource: name, withExtension: "m4a")
                ?? Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "Sounds") ?? Bundle.main.url(forResource: name, withExtension: "m4a", subdirectory: "Sounds") else { return nil }
        let p = try? AVAudioPlayer(contentsOf: url)
        p?.prepareToPlay()
        return p
    }

    func play(_ name: String, volume: Float = 1, rate: Float = 1) {
        guard sfxVolume > 0.001, let pool = pools[name], !pool.isEmpty else { return }
        let i = (poolIndex[name] ?? 0) % pool.count
        poolIndex[name] = i + 1
        let p = pool[i]
        p.volume = sfxVolume * volume
        if rate != 1 { p.enableRate = true; p.rate = rate }
        p.currentTime = 0
        p.play()
    }

    func playMusic(_ name: String) {
        guard musicName != name else { if music?.isPlaying == false { music?.play() }; return }
        musicName = name
        music?.stop()
        music = Self.player(name)
        music?.numberOfLoops = -1
        music?.volume = musicVolume * 0.55
        music?.play()
    }

    func stopMusic() { music?.stop(); musicName = "" }

    func startEngine() { engine?.volume = sfxVolume * engineLevel; engine?.currentTime = 0; engine?.play() }
    func stopEngine() { engine?.stop() }
    /// 0...1 speed fraction; nitro adds growl.
    func updateEngine(speedFraction: Double, nitro: Bool) {
        guard let e = engine else { return }
        e.rate = Float(0.75 + speedFraction * 0.95 + (nitro ? 0.15 : 0))
        engineLevel = Float(0.28 + speedFraction * 0.22 + (nitro ? 0.12 : 0))
        e.volume = sfxVolume * engineLevel
    }
}
