import SwiftUI
import SpeedRushCore

struct DailyRewardView: View {
    @EnvironmentObject var app: AppModel
    @State private var claimed: DailyRewardDay? = nil
    @State private var bonusDone = false
    var body: some View {
        let idx = app.profile.rewardIndex(today: app.today)
        let canClaim = app.dailyAvailable
        ZStack {
            Theme.backdrop.ignoresSafeArea()
            VStack(spacing: 0) {
                ScreenHeader(title: L("menu.daily", "Daily"))
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        VStack(spacing: 4) {
                            Image(systemName: "flame.fill").font(.system(size: 34)).foregroundStyle(Theme.rushGradient)
                            Text(L("daily.streak", "%d-day streak", app.profile.rewardStreak)).font(Theme.display(28)).foregroundStyle(.white)
                            Text(L("daily.sub", "Log in every day - day 7 pays the most. Miss a day and the streak resets."))
                                .font(Theme.body(13)).foregroundStyle(Theme.sub).multilineTextAlignment(.center)
                        }
                        .padding(.top, 6)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                            ForEach(0..<DailyRewards.ladder.count, id: \.self) { i in
                                dayTile(i, current: idx, canClaim: canClaim)
                            }
                        }
                        if canClaim {
                            BigButton(title: L("daily.claim", "Claim reward"), icon: "gift.fill") { claimed = app.claimDaily() }
                                .accessibilityIdentifier("claimDaily")
                        } else {
                            Label(L("daily.come_back", "Come back tomorrow for your next reward"), systemImage: "clock.fill")
                                .font(Theme.body(14)).foregroundStyle(Theme.sub).frame(maxWidth: .infinity).frame(height: 52).panel()
                            if app.profile.rewardBonusClaimedDay != app.today && !bonusDone {
                                Button {
                                    app.claimDailyBonusViaAd { ok in bonusDone = ok }
                                } label: {
                                    Label(L("daily.bonus", "Watch ad: claim today's reward again"), systemImage: "play.rectangle.fill")
                                        .font(Theme.title(15)).foregroundStyle(.black).frame(maxWidth: .infinity).frame(height: 50)
                                        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.gold))
                                }
                                .buttonStyle(PressStyle())
                                .accessibilityIdentifier("dailyBonus")
                            }
                        }
                    }
                    .padding(.horizontal, 16).padding(.bottom, 30)
                }
            }
            if let c = claimed {
                Color.black.opacity(0.6).ignoresSafeArea().onTapGesture { claimed = nil }
                VStack(spacing: 12) {
                    Text(L("daily.got", "REWARD CLAIMED")).font(Theme.display(26)).foregroundStyle(Theme.gold)
                    HStack(spacing: 16) {
                        if c.coins > 0 { HStack(spacing: 6) { CoinIcon(size: 30); Text("+" + Fmt.int(c.coins)).font(Theme.digits(30)) } }
                        if c.gems > 0 { HStack(spacing: 6) { GemIcon(size: 28); Text("+\(c.gems)").font(Theme.digits(30)) } }
                    }
                    .foregroundStyle(.white)
                    BigButton(title: L("common.nice", "Nice!")) { claimed = nil }
                }
                .padding(24).frame(maxWidth: 320).panel(22)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: claimed)
    }

    private func dayTile(_ i: Int, current: Int, canClaim: Bool) -> some View {
        let r = DailyRewards.ladder[i]
        let done = i < current || (i == current && !canClaim)
        let isToday = i == current && canClaim
        return VStack(spacing: 6) {
            Text(L("daily.day", "Day %d", i + 1)).font(Theme.title(11)).foregroundStyle(isToday ? .black : Theme.sub)
            if r.gems > 0 { GemIcon(size: 24) } else { CoinIcon(size: 26) }
            Text(r.gems > 0 ? "\(r.gems)" : Fmt.compact(r.coins)).font(Theme.digits(14)).foregroundStyle(isToday ? .black : .white)
        }
        .frame(maxWidth: .infinity).frame(height: i == 6 ? 100 : 92)
        .background(RoundedRectangle(cornerRadius: 14).fill(isToday ? AnyShapeStyle(Theme.gold) : AnyShapeStyle(Theme.panel)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(i == 6 ? Theme.gold.opacity(0.7) : Theme.line))
        .overlay { if done { Image(systemName: "checkmark.circle.fill").font(.system(size: 26)).foregroundStyle(Theme.good).background(Circle().fill(.black.opacity(0.4))) } }
    }
}
