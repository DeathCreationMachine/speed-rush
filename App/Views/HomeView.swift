import SwiftUI
import SpeedRushCore

struct HomeView: View {
    @EnvironmentObject var app: AppModel
    @StateObject private var showcase = ShowcaseScene()

    var body: some View {
        let car = Catalog.car(app.profile.selectedCar)
        ZStack {
            Theme.backdrop.ignoresSafeArea()
            ShowcaseView(showcase: showcase).ignoresSafeArea()
                .environment(\.layoutDirection, .leftToRight)
            LinearGradient(colors: [.black.opacity(0.55), .clear, .clear, .black.opacity(0.9)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea().allowsHitTesting(false)
            VStack(spacing: 0) {
                topBar
                LogoView().padding(.top, 10)
                Spacer()
                carPlate(car)
                quickRow.padding(.top, 14)
                BigButton(title: L("menu.race", "Race"), icon: "flag.checkered") { app.startRace() }
                    .accessibilityIdentifier("play")
                    .padding(.top, 14)
                bottomRow.padding(.top, 12)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 8)
        }
        .onAppear { showcase.useHomeFraming(); showcase.show(car, loadout: app.profile.loadout(for: car.id)) }
        .onChange(of: app.profile.selectedCar) { _, _ in
            let c = Catalog.car(app.profile.selectedCar)
            showcase.show(c, loadout: app.profile.loadout(for: c.id))
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(Theme.panelHi)
                Circle().trim(from: 0, to: levelFraction).stroke(Theme.gem, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                Text("\(app.profile.level)").font(Theme.digits(17)).foregroundStyle(.white)
            }
            .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 0) {
                Text(L("home.level", "LEVEL")).font(Theme.title(10)).foregroundStyle(Theme.sub)
                Text(L("home.best", "Best %@", Fmt.int(app.profile.bestScore))).font(Theme.body(13)).foregroundStyle(.white)
            }
            Spacer()
            CurrencyBar()
        }
        .padding(.top, 6)
    }

    private var levelFraction: Double {
        let need = Leveling.xpForLevel(app.profile.level)
        return need > 0 ? min(1, Double(app.profile.xp) / Double(need)) : 0
    }

    private func carPlate(_ car: CarSpec) -> some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(car.tier.label.uppercased()).font(Theme.title(12)).foregroundStyle(Theme.tierColor(car.tier))
                Text(car.name.uppercased()).font(Theme.display(30)).foregroundStyle(.white)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(L("home.top", "TOP")).font(Theme.title(10)).foregroundStyle(Theme.sub)
                Text("\(Int(180 + car.stats.topSpeed * 160)) km/h").font(Theme.digits(18)).foregroundStyle(.white)
            }
        }
    }

    private var quickRow: some View {
        HStack(spacing: 10) {
            QuickTile(icon: "gift.fill", title: L("menu.daily", "Daily"), badge: app.dailyAvailable ? "!" : nil, id: "daily") { app.go(.daily) }
            QuickTile(icon: "target", title: L("menu.missions", "Missions"), badge: app.missionsClaimable > 0 ? "\(app.missionsClaimable)" : nil, id: "missions") { app.go(.missions) }
            QuickTile(icon: "trophy.fill", title: L("menu.leaders", "Ranks"), badge: nil, id: "leaders") { app.gameCenter.showLeaderboards() }
            QuickTile(icon: "gearshape.fill", title: L("menu.settings", "Settings"), badge: nil, id: "settings") { app.go(.settings) }
        }
    }

    private var bottomRow: some View {
        HStack(spacing: 10) {
            SecondaryButton(title: L("menu.garage", "Garage"), icon: "car.fill") { app.go(.garage) }
                .accessibilityIdentifier("garage")
            SecondaryButton(title: L("menu.shop", "Shop"), icon: "bag.fill") { app.go(.shop) }
                .accessibilityIdentifier("shop")
        }
    }
}

struct QuickTile: View {
    let icon: String
    let title: String
    let badge: String?
    let id: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 20, weight: .bold)).foregroundStyle(.white)
                Text(title).font(Theme.body(11)).foregroundStyle(Theme.sub).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity).frame(height: 62)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.panel.opacity(0.85)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.line))
            .overlay(alignment: .topTrailing) {
                if let badge {
                    Text(badge).font(Theme.digits(11)).foregroundStyle(.white)
                        .frame(minWidth: 18, minHeight: 18).padding(.horizontal, 3)
                        .background(Capsule().fill(Theme.rush)).offset(x: 4, y: -5)
                }
            }
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier(id)
    }
}

struct LogoView: View {
    var body: some View {
        VStack(spacing: -6) {
            Text("SPEED")
                .font(.custom("ChakraPetch-BoldItalic", size: 54))
                .foregroundStyle(LinearGradient(colors: [.white, Color(white: 0.75)], startPoint: .top, endPoint: .bottom))
            Text("RUSH")
                .font(.custom("ChakraPetch-BoldItalic", size: 66))
                .foregroundStyle(Theme.rushGradient)
                .overlay(alignment: .leading) {
                    VStack(spacing: 5) {
                        ForEach(0..<3) { i in Capsule().fill(Theme.rush.opacity(1 - Double(i) * 0.3)).frame(width: 40 - CGFloat(i) * 9, height: 4) }
                    }
                    .offset(x: -50)
                }
        }
        .shadow(color: Theme.rush.opacity(0.35), radius: 18)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel("Speed Rush")
    }
}
