import SwiftUI
import SpeedRushCore

struct GarageView: View {
    @EnvironmentObject var app: AppModel
    @StateObject private var showcase = ShowcaseScene()
    @State private var viewing: String = ""
    @State private var tab: GarageTab = .cars
    @State private var kind: CosmeticKind = .paint
    @State private var confirmCar: CarSpec? = nil

    enum GarageTab { case cars, style }

    var body: some View {
        let car = Catalog.car(viewing.isEmpty ? app.profile.selectedCar : viewing)
        let owned = app.profile.owns(car.id)
        ZStack(alignment: .top) {
            Theme.backdrop.ignoresSafeArea()
            ShowcaseView(showcase: showcase).frame(height: 340).padding(.top, 40)
                .environment(\.layoutDirection, .leftToRight)
            VStack(spacing: 0) {
                ScreenHeader(title: L("menu.garage", "Garage"))
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(car.tier.label.uppercased()).font(Theme.title(12)).foregroundStyle(Theme.tierColor(car.tier))
                        Text(car.name.uppercased()).font(Theme.display(28)).foregroundStyle(.white)
                        Text(L("car.tag.\(car.id)", car.tagline)).font(Theme.body(12)).foregroundStyle(Theme.sub)
                    }
                    Spacer()
                }
                .padding(.horizontal, 18)
                Spacer().frame(height: 210)
                VStack(spacing: 6) {
                    StatBar(label: L("stat.accel", "Acceleration"), value: car.stats.acceleration)
                    StatBar(label: L("stat.top", "Top speed"), value: car.stats.topSpeed)
                    StatBar(label: L("stat.handling", "Handling"), value: car.stats.handling)
                    StatBar(label: L("stat.nitro", "Nitro"), value: car.stats.nitro)
                }
                .padding(.horizontal, 18)
                actionButton(car, owned: owned).padding(.horizontal, 18).padding(.top, 10)
                Picker("", selection: $tab) {
                    Text(L("garage.cars", "Cars")).tag(GarageTab.cars)
                    Text(L("garage.style", "Customize")).tag(GarageTab.style)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 18).padding(.top, 12)
                .accessibilityIdentifier("garageTabs")
                if tab == .cars { carList } else { styleList(car, owned: owned) }
            }
        }
        .onAppear { if viewing.isEmpty { viewing = app.profile.selectedCar }; refresh() }
        .onChange(of: viewing) { _, _ in refresh() }
        .onChange(of: app.profile) { _, _ in refresh() }
        .alert(item: $confirmCar) { c in
            Alert(title: Text(L("garage.buy_title", "Unlock %@?", c.name)), message: Text(priceText(c)),
                  primaryButton: .default(Text(L("garage.unlock", "Unlock"))) { _ = app.buyCar(c.id); refresh() },
                  secondaryButton: .cancel(Text(L("common.cancel", "Cancel"))))
        }
    }

    private func refresh() {
        let c = Catalog.car(viewing.isEmpty ? app.profile.selectedCar : viewing)
        showcase.show(c, loadout: app.profile.loadout(for: c.id))
    }

    private func priceText(_ c: CarSpec) -> String {
        switch c.unlock {
        case .free: return L("price.free", "Free")
        case .coins(let n, let lvl): return L("price.coins_lvl", "%@ coins - level %d", Fmt.int(n), lvl)
        case .gems(let n): return L("price.gems", "%@ Rush Gems", Fmt.int(n))
        case .limited(let g, _): return L("price.limited", "%@ Rush Gems or in a bundle", Fmt.int(g))
        }
    }

    @ViewBuilder private func actionButton(_ car: CarSpec, owned: Bool) -> some View {
        if owned {
            if app.profile.selectedCar == car.id {
                HStack(spacing: 10) {
                    Label(L("garage.selected", "Selected"), systemImage: "checkmark.circle.fill")
                        .font(Theme.title(16)).foregroundStyle(Theme.good).frame(maxWidth: .infinity).frame(height: 52).panel()
                    BigButton(title: L("menu.race", "Race"), icon: "flag.checkered") { app.startRace() }.frame(maxWidth: .infinity)
                }
            } else {
                BigButton(title: L("garage.select", "Select"), icon: "checkmark") { app.select(car.id) }
                    .accessibilityIdentifier("selectCar")
            }
        } else {
            Button { confirmCar = car } label: {
                HStack(spacing: 8) {
                    Image(systemName: "lock.open.fill")
                    switch car.unlock {
                    case .coins(let n, let lvl):
                        CoinIcon(size: 20); Text(Fmt.int(n)).font(Theme.digits(20))
                        if app.profile.level < lvl { Text(L("garage.lvl", "LV %d", lvl)).font(Theme.title(12)).opacity(0.8) }
                    case .gems(let n), .limited(let n, _):
                        GemIcon(size: 18); Text(Fmt.int(n)).font(Theme.digits(20))
                    case .free: Text(L("price.free", "Free"))
                    }
                }
                .foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 56)
                .background(RoundedRectangle(cornerRadius: 16).fill(Theme.rushGradient))
            }
            .buttonStyle(PressStyle())
            .accessibilityIdentifier("buyCar")
            if case .limited(_, let bundle) = car.unlock, let info = Products.info(bundle) {
                Button { app.go(.shop) } label: {
                    Text(L("garage.in_bundle", "Also in %@", L(info.titleKey, info.fallbackTitle))).font(Theme.body(12)).foregroundStyle(Theme.gold)
                }
                .padding(.top, 4)
            }
        }
    }

    private var carList: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Catalog.cars) { c in
                    let owned = app.profile.owns(c.id)
                    Button { viewing = c.id; Haptics.tap() } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Circle().fill(Theme.tierColor(c.tier)).frame(width: 8, height: 8)
                                Spacer()
                                if app.profile.selectedCar == c.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.good).font(.system(size: 14)) }
                                else if !owned { Image(systemName: "lock.fill").foregroundStyle(Theme.sub).font(.system(size: 12)) }
                            }
                            Spacer()
                            Text(c.name).font(Theme.title(15)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                            Text(c.tier.label).font(Theme.body(11)).foregroundStyle(Theme.tierColor(c.tier))
                        }
                        .padding(10)
                        .frame(width: 112, height: 84)
                        .background(RoundedRectangle(cornerRadius: 14).fill(viewing == c.id ? Theme.panelHi : Theme.panel))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(viewing == c.id ? Theme.rush : Theme.line, lineWidth: viewing == c.id ? 2 : 1))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityIdentifier("car_\(c.id)")
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 12)
        }
    }

    private func kindLabel(_ k: CosmeticKind) -> String {
        switch k {
        case .paint: return L("cos.paint", "Paint")
        case .wheels: return L("cos.wheels", "Wheels")
        case .underglow: return L("cos.glow", "Underglow")
        case .decal: return L("cos.decal", "Decals")
        case .spoiler: return L("cos.spoiler", "Spoiler")
        case .nitroFlame: return L("cos.flame", "Nitro flame")
        case .trail: return L("cos.trail", "Trail")
        }
    }

    private func styleList(_ car: CarSpec, owned: Bool) -> some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(CosmeticKind.allCases, id: \.self) { k in
                        Button { kind = k } label: {
                            Text(kindLabel(k)).font(Theme.title(13)).foregroundStyle(kind == k ? .black : .white)
                                .padding(.horizontal, 12).frame(height: 30)
                                .background(Capsule().fill(kind == k ? Theme.gold : Theme.panelHi))
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, 18)
            }
            .padding(.top, 10)
            if !owned {
                Text(L("garage.own_first", "Unlock this car to customize it")).font(Theme.body(13)).foregroundStyle(Theme.sub).padding(.top, 20)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Catalog.cosmetics(of: kind)) { item in
                            CosmeticTile(item: item, car: car)
                        }
                    }
                    .padding(.horizontal, 18).padding(.vertical, 4)
                }
            }
        }
    }
}

struct CosmeticTile: View {
    @EnvironmentObject var app: AppModel
    let item: Cosmetic
    let car: CarSpec
    var body: some View {
        let owned = app.profile.ownsCosmetic(item.id, car: car.id)
        let equipped = app.profile.loadout(for: car.id).id(for: item.kind) == item.id
        Button(action: tap) {
            VStack(spacing: 6) {
                swatch.frame(width: 46, height: 46)
                Text(cosName(item.id)).font(Theme.body(11)).foregroundStyle(.white).lineLimit(2).multilineTextAlignment(.center).frame(height: 28)
                Group {
                    if equipped { Text(L("cos.equipped", "Equipped")).foregroundStyle(Theme.good) }
                    else if owned { Text(L("cos.owned", "Owned")).foregroundStyle(Theme.sub) }
                    else if let g = item.gemPrice { HStack(spacing: 3) { GemIcon(size: 11); Text("\(g)") }.foregroundStyle(.white) }
                    else if let c = item.coinPrice { HStack(spacing: 3) { CoinIcon(size: 12); Text(Fmt.compact(c)) }.foregroundStyle(.white) }
                    else if item.packOnly != nil { Label(L("cos.pack", "Pack"), systemImage: "bag.fill").foregroundStyle(Theme.gold) }
                }
                .font(Theme.digits(12))
            }
            .padding(8).frame(width: 90, height: 118)
            .background(RoundedRectangle(cornerRadius: 14).fill(equipped ? Theme.panelHi : Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(equipped ? Theme.good : (rarityColor.opacity(0.5)), lineWidth: equipped ? 2 : 1))
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("cos_\(item.id)")
    }

    private var rarityColor: Color {
        switch item.rarity { case .free: return .white.opacity(0.3); case .basic: return Theme.gem; case .premium: return Theme.rush; case .legendary: return Theme.gold }
    }

    @ViewBuilder private var swatch: some View {
        let c = ModelLibrary.color(item.color)
        switch item.kind {
        case .paint:
            Circle().fill(LinearGradient(colors: [Color(c), Color(item.color2.map { ModelLibrary.color($0) } ?? c.withAlphaComponent(0.7))], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(Circle().stroke(.white.opacity(0.25)))
        case .wheels:
            ZStack { Circle().fill(Color(white: 0.1)); Circle().stroke(Color(c), lineWidth: 6).padding(7); Image(systemName: "asterisk").foregroundStyle(Color(c)) }
        case .underglow:
            Circle().fill(RadialGradient(colors: [Color(c), .clear], center: .center, startRadius: 2, endRadius: 24))
        case .decal:
            RoundedRectangle(cornerRadius: 8).fill(Color(white: 0.2)).overlay(Image(systemName: "line.3.horizontal").font(.system(size: 22, weight: .bold)).foregroundStyle(Color(c)))
        case .spoiler:
            Image(systemName: "wind").font(.system(size: 24, weight: .bold)).foregroundStyle(.white)
        case .nitroFlame:
            Image(systemName: "flame.fill").font(.system(size: 26)).foregroundStyle(Color(c))
        case .trail:
            Image(systemName: "sparkles").font(.system(size: 24)).foregroundStyle(Color(c))
        }
    }

    private func tap() {
        if app.profile.ownsCosmetic(item.id, car: car.id) { app.equip(item.id, car: car.id) }
        else if item.packOnly != nil && item.gemPrice == nil && item.coinPrice == nil { app.go(.shop) }
        else { _ = app.buyCosmetic(item.id, car: car.id) }
    }
}


func cosName(_ id: String) -> String { L("cos.\(id)", Catalog.cosmetic(id)?.name ?? id) }
