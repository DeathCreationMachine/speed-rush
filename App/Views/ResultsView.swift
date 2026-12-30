import SwiftUI
import SpeedRushCore

struct ResultsView: View {
    @EnvironmentObject var app: AppModel
    @ObservedObject var game: GameController
    @State private var appear = false
    private let reviveGemCost = 15

    var body: some View {
        let s = game.sim.stats
        ZStack {
            LinearGradient(colors: [.black.opacity(0.35), .black.opacity(0.92)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    Text(L("res.title", "CRASHED")).font(Theme.display(44)).foregroundStyle(Theme.rush)
                        .shadow(color: Theme.rush.opacity(0.5), radius: 14)
                        .padding(.top, 24)
                    if game.reward?.newBestScore == true || game.reward?.newBestDistance == true {
                        Label(L("res.record", "NEW PERSONAL RECORD"), systemImage: "crown.fill")
                            .font(Theme.title(16)).foregroundStyle(.black)
                            .padding(.horizontal, 16).padding(.vertical, 8)
                            .background(Capsule().fill(Theme.gold))
                            .scaleEffect(appear ? 1 : 0.4)
                    }
                    VStack(spacing: 2) {
                        Text(L("res.score", "SCORE")).font(Theme.title(13)).foregroundStyle(Theme.sub)
                        Text(Fmt.int(s.score)).font(Theme.digits(56)).foregroundStyle(.white)
                    }
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        statTile(L("res.distance", "Distance"), Fmt.metres(s.distance), "flag.checkered")
                        statTile(L("res.near", "Near misses"), Fmt.int(s.nearMisses), "bolt.fill")
                        statTile(L("res.combo", "Best combo"), "x\(s.bestCombo)", "flame.fill")
                        statTile(L("res.top", "Top speed"), "\(s.topSpeedKmh) km/h", "speedometer")
                    }
                    rewardsPanel
                    if let r = game.reward, !r.completedMissions.isEmpty {
                        Label(L("res.missions", "%d mission(s) completed - claim them in Missions", r.completedMissions.count), systemImage: "checkmark.seal.fill")
                            .font(Theme.body(14)).foregroundStyle(Theme.good)
                    } else {
                        missionPreview
                    }
                    actions
                }
                .padding(.horizontal, 20).padding(.bottom, 30)
            }
        }
        .onAppear {
            game.finalize()
            // first natural break: consent + ATT + ad SDK start (never on first launch)
            if !LaunchArgs.uiTesting { AdsManager.shared.startIfNeeded(from: UIApplication.topViewController()) }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.15)) { appear = true }
            if game.reward?.newBestScore == true { Haptics.success(); AudioManager.shared.play("reward") }
        }
    }

    private func statTile(_ t: String, _ v: String, _ icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.rush).frame(width: 22)
            VStack(alignment: .leading, spacing: 0) {
                Text(t).font(Theme.body(12)).foregroundStyle(Theme.sub)
                Text(v).font(Theme.digits(19)).foregroundStyle(.white)
            }
            Spacer(minLength: 0)
        }
        .padding(12).panel()
    }

    private var rewardsPanel: some View {
        let earned = game.reward?.coins ?? 0
        return VStack(spacing: 10) {
            HStack {
                Text(L("res.earned", "Earned")).font(Theme.title(16)).foregroundStyle(.white)
                Spacer()
                HStack(spacing: 6) {
                    CoinIcon(size: 22)
                    Text("+" + Fmt.int(game.doubled ? earned * 2 : earned)).font(Theme.digits(24)).foregroundStyle(Theme.gold)
                }
                Text("+\(game.reward?.xp ?? 0) XP").font(Theme.digits(15)).foregroundStyle(Theme.gem)
            }
            if !game.doubled && earned > 0 {
                Button { game.doubleCoins() } label: {
                    HStack {
                        Image(systemName: "play.rectangle.fill")
                        Text(L("res.double", "Watch ad: double coins")).font(Theme.title(15))
                    }
                    .foregroundStyle(.black).frame(maxWidth: .infinity).frame(height: 44)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Theme.gold))
                }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("double")
            }
            if game.reward?.leveledUp == true {
                Label(L("res.levelup", "Level up! You're now level %d", app.profile.level), systemImage: "arrow.up.circle.fill")
                    .font(Theme.body(14)).foregroundStyle(Theme.good)
            }
        }
        .padding(14).panel()
    }

    private var missionPreview: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("res.mission_progress", "Mission progress")).font(Theme.title(14)).foregroundStyle(Theme.sub)
            ForEach(app.profile.dailyMissions.prefix(3)) { m in
                HStack {
                    Text(MissionText.title(m)).font(Theme.body(13)).foregroundStyle(.white).lineLimit(1)
                    Spacer()
                    Text("\(Fmt.int(m.progress))/\(Fmt.int(m.target))").font(Theme.digits(13)).foregroundStyle(m.isComplete ? Theme.good : Theme.sub)
                }
                ProgressView(value: Double(m.progress), total: Double(m.target)).tint(m.isComplete ? Theme.good : Theme.rush)
            }
        }
        .padding(14).panel()
    }

    private var actions: some View {
        VStack(spacing: 10) {
            if game.canRevive {
                HStack(spacing: 10) {
                    Button { game.revive(viaAd: true) } label: {
                        VStack(spacing: 2) {
                            Label(L("res.revive", "Revive"), systemImage: "play.rectangle.fill").font(Theme.title(16))
                            Text(L("res.revive_ad", "Watch an ad")).font(Theme.body(11)).opacity(0.8)
                        }
                        .foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 56)
                        .background(RoundedRectangle(cornerRadius: 14).fill(LinearGradient(colors: [Color(red: 0.1, green: 0.7, blue: 0.5), Color(red: 0.05, green: 0.45, blue: 0.35)], startPoint: .top, endPoint: .bottom)))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityIdentifier("revive")
                    Button { if !game.reviveWithGems(cost: reviveGemCost) { app.toast = L("err.gems", "Not enough Rush Gems") } } label: {
                        VStack(spacing: 2) {
                            HStack(spacing: 4) { GemIcon(size: 15); Text("\(reviveGemCost)").font(Theme.digits(17)) }
                            Text(L("res.revive_gems", "Revive with gems")).font(Theme.body(11)).opacity(0.8)
                        }
                        .foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 56)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.panelHi))
                    }
                    .buttonStyle(PressStyle())
                }
            }
            BigButton(title: L("res.retry", "Race again"), icon: "arrow.clockwise") {
                game.betweenRuns { app.restartRace() }
            }
            .accessibilityIdentifier("retry")
            HStack(spacing: 10) {
                SecondaryButton(title: L("menu.garage", "Garage"), icon: "car.fill") { game.betweenRuns { app.go(.garage) } }
                SecondaryButton(title: L("menu.home", "Home"), icon: "house.fill") { game.betweenRuns { app.go(.home) } }
            }
        }
    }
}

enum MissionText {
    static func title(_ m: Mission) -> String {
        let n = Fmt.int(m.target)
        switch m.type {
        case .driveTotal: return L("m.drive_total", "Drive %@ m in total", n)
        case .driveSingleRun: return L("m.drive_single", "Drive %@ m in one run", n)
        case .collectCoins: return L("m.coins", "Collect %@ coins", n)
        case .nearMisses: return L("m.near", "Perform %@ near misses", n)
        case .overtakes: return L("m.overtake", "Avoid %@ traffic vehicles", n)
        case .useNitro: return L("m.nitro", "Use nitro %@ times", n)
        case .reachSpeed: return L("m.speed", "Reach %@ km/h", n)
        case .scoreSingleRun: return L("m.score", "Score %@ in one run", n)
        case .playRuns: return L("m.runs", "Finish %@ races", n)
        case .comboX: return L("m.combo", "Reach a x%@ near-miss combo", n)
        }
    }
}
