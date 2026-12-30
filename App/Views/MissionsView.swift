import SwiftUI
import SpeedRushCore

struct MissionsView: View {
    @EnvironmentObject var app: AppModel
    @State private var tab = 0
    var body: some View {
        ZStack {
            Theme.backdrop.ignoresSafeArea()
            VStack(spacing: 0) {
                ScreenHeader(title: L("menu.missions", "Missions"))
                Picker("", selection: $tab) {
                    Text(L("mis.daily", "Daily")).tag(0)
                    Text(L("mis.weekly", "Weekly")).tag(1)
                    Text(L("mis.ach", "Achievements")).tag(2)
                }
                .pickerStyle(.segmented).padding(.horizontal, 16).padding(.bottom, 10)
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 10) {
                        switch tab {
                        case 0:
                            header(L("mis.daily_h", "New missions every day"), icon: "sun.max.fill")
                            ForEach(app.profile.dailyMissions) { MissionRow(mission: $0) }
                        case 1:
                            header(L("mis.weekly_h", "Weekly challenges - bigger rewards"), icon: "calendar")
                            ForEach(app.profile.weeklyMissions) { MissionRow(mission: $0) }
                        default:
                            ForEach(Achievements.all) { AchievementRow(ach: $0) }
                        }
                    }
                    .padding(.horizontal, 16).padding(.bottom, 30)
                }
            }
        }
    }
    private func header(_ t: String, icon: String) -> some View {
        Label(t, systemImage: icon).font(Theme.body(13)).foregroundStyle(Theme.sub).frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct MissionRow: View {
    @EnvironmentObject var app: AppModel
    let mission: Mission
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().stroke(.white.opacity(0.1), lineWidth: 5)
                Circle().trim(from: 0, to: min(1, Double(mission.progress) / Double(max(1, mission.target))))
                    .stroke(mission.isComplete ? Theme.good : Theme.rush, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                Image(systemName: icon).font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
            }
            .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 4) {
                Text(MissionText.title(mission)).font(Theme.title(15)).foregroundStyle(.white)
                Text("\(Fmt.int(min(mission.progress, mission.target))) / \(Fmt.int(mission.target))").font(Theme.digits(12)).foregroundStyle(Theme.sub)
                HStack(spacing: 8) {
                    if mission.rewardCoins > 0 { HStack(spacing: 3) { CoinIcon(size: 13); Text(Fmt.int(mission.rewardCoins)) } }
                    if mission.rewardGems > 0 { HStack(spacing: 3) { GemIcon(size: 12); Text("\(mission.rewardGems)") } }
                }
                .font(Theme.digits(12)).foregroundStyle(.white)
            }
            Spacer()
            if mission.claimed {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 24)).foregroundStyle(Theme.good)
            } else if mission.isComplete {
                Button { app.claimMission(mission.id) } label: {
                    Text(L("mis.claim", "Claim")).font(Theme.title(14)).foregroundStyle(.black)
                        .padding(.horizontal, 16).frame(height: 36).background(Capsule().fill(Theme.gold))
                }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("claim_\(mission.id)")
            }
        }
        .padding(12).panel(16)
    }
    private var icon: String {
        switch mission.type {
        case .driveTotal, .driveSingleRun: return "flag.checkered"
        case .collectCoins: return "circle.circle.fill"
        case .nearMisses, .comboX: return "bolt.fill"
        case .overtakes: return "car.2.fill"
        case .useNitro: return "flame.fill"
        case .reachSpeed: return "speedometer"
        case .scoreSingleRun: return "star.fill"
        case .playRuns: return "flag.checkered"
        }
    }
}

struct AchievementRow: View {
    @EnvironmentObject var app: AppModel
    let ach: Achievement
    var body: some View {
        let p = app.profile.achievementProgress(ach)
        let done = p >= ach.target
        let claimed = app.profile.claimedAchievements.contains(ach.id)
        HStack(spacing: 12) {
            Image(systemName: done ? "trophy.fill" : "trophy")
                .font(.system(size: 20, weight: .bold)).foregroundStyle(done ? Theme.gold : Theme.sub)
                .frame(width: 44, height: 44).background(Circle().fill(Theme.panelHi))
            VStack(alignment: .leading, spacing: 4) {
                Text(L(ach.titleKey, ach.fallbackTitle)).font(Theme.title(15)).foregroundStyle(.white)
                ProgressView(value: Double(p), total: Double(ach.target)).tint(done ? Theme.good : Theme.rush)
                Text("\(Fmt.int(p)) / \(Fmt.int(ach.target))").font(Theme.digits(11)).foregroundStyle(Theme.sub)
            }
            Spacer(minLength: 6)
            if claimed { Image(systemName: "checkmark.seal.fill").font(.system(size: 22)).foregroundStyle(Theme.good) }
            else if done {
                Button { app.claimAchievement(ach.id) } label: {
                    HStack(spacing: 4) { GemIcon(size: 12); Text("\(ach.gems)") }
                        .font(Theme.digits(14)).foregroundStyle(.black).padding(.horizontal, 12).frame(height: 34).background(Capsule().fill(Theme.gold))
                }
                .buttonStyle(PressStyle())
            } else {
                HStack(spacing: 3) { GemIcon(size: 12); Text("\(ach.gems)") }.font(Theme.digits(13)).foregroundStyle(Theme.sub)
            }
        }
        .padding(12).panel(16)
    }
}
