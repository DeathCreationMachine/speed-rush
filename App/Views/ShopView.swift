import SwiftUI
import SpeedRushCore

enum Links {
    static let privacy = URL(string: "https://deathcreationmachine.github.io/speed-rush/privacy.html")!
    static let terms = URL(string: "https://deathcreationmachine.github.io/speed-rush/terms.html")!
    static let support = URL(string: "https://deathcreationmachine.github.io/speed-rush/support.html")!
    static let eula = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let mail = URL(string: "mailto:squidsaifsupport@gmail.com")!
}

struct ShopView: View {
    @EnvironmentObject var app: AppModel
    @ObservedObject var store: StoreManager

    var body: some View {
        ZStack {
            Theme.backdrop.ignoresSafeArea()
            VStack(spacing: 0) {
                ScreenHeader(title: L("menu.shop", "Shop"))
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        section(L("shop.bundles", "Bundles"))
                        ForEach([Products.bundleStarter, Products.bundleSports, Products.bundleGarage, Products.bundleLegendary], id: \.self) { id in
                            if let info = Products.info(id) { BundleCard(info: info, store: store) }
                        }
                        section(L("shop.gems", "Rush Gems"))
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach([Products.gems100, Products.gems550, Products.gems1200, Products.gems2500], id: \.self) { id in
                                if let info = Products.info(id) { GemCard(info: info, store: store) }
                            }
                        }
                        section(L("shop.packs", "Style packs"))
                        ForEach([Products.packNeon, Products.packChrome, Products.packAurora], id: \.self) { id in
                            if let info = Products.info(id) { PackRow(info: info, store: store) }
                        }
                        if let info = Products.info(Products.removeAds) { PackRow(info: info, store: store) }
                        Button { Task { await store.restore() } } label: {
                            HStack {
                                if store.busyProduct == "restore" { ProgressView().tint(.white) }
                                Text(L("shop.restore", "Restore purchases")).font(Theme.title(16))
                            }
                            .foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 50).panel()
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityIdentifier("restore")
                        legal
                    }
                    .padding(.horizontal, 16).padding(.bottom, 30)
                }
            }
        }
        .alert(item: $store.message) { m in
            Alert(title: Text(m.title), message: Text(m.body), dismissButton: .default(Text(L("common.ok", "OK"))))
        }
        .onAppear { Analytics.track("shop_view") }
    }

    private func section(_ t: String) -> some View {
        Text(t.uppercased()).font(Theme.title(14)).foregroundStyle(Theme.sub).padding(.top, 6)
    }

    private var legal: some View {
        VStack(spacing: 8) {
            Text(L("shop.legal", "Payment is charged to your Apple Account. Gems are consumable and not restorable; bundles, packs and Remove Ads are one-time purchases you can restore on any device."))
                .font(Theme.body(11)).foregroundStyle(Theme.sub).multilineTextAlignment(.center)
            HStack(spacing: 16) {
                Link(L("legal.terms", "Terms"), destination: Links.terms)
                Link(L("legal.privacy", "Privacy"), destination: Links.privacy)
                Link("EULA", destination: Links.eula)
            }
            .font(Theme.body(12)).tint(Theme.gem)
        }
        .frame(maxWidth: .infinity).padding(.top, 6)
    }
}

struct PriceButton: View {
    @EnvironmentObject var app: AppModel
    let id: String
    let fallback: String
    @ObservedObject var store: StoreManager
    var owned: Bool = false
    var body: some View {
        Button { Task { await store.buy(id) } } label: {
            Group {
                if owned { Label(L("shop.owned", "Owned"), systemImage: "checkmark") }
                else if store.busyProduct == id { ProgressView().tint(.black) }
                else { Text(store.price(id) ?? (LaunchArgs.uiTesting ? "$" + fallback : "...")) }
            }
            .font(Theme.digits(16)).foregroundStyle(owned ? Theme.good : .black)
            .frame(minWidth: 86).frame(height: 40).padding(.horizontal, 10)
            .background(Capsule().fill(owned ? AnyShapeStyle(Theme.panelHi) : AnyShapeStyle(Theme.gold)))
        }
        .buttonStyle(PressStyle())
        .disabled(owned || store.busyProduct != nil)
        .accessibilityIdentifier("buy_\(id)")
    }
}

struct BundleCard: View {
    @EnvironmentObject var app: AppModel
    let info: ProductInfo
    @ObservedObject var store: StoreManager
    var body: some View {
        let owned = app.profile.ownedProducts.contains(info.id)
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L(info.titleKey, info.fallbackTitle).uppercased()).font(Theme.display(21)).foregroundStyle(.white)
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(info.cars, id: \.self) { c in
                        Label(Catalog.car(c).name + "  -  " + Catalog.car(c).tier.label, systemImage: "car.side.fill")
                    }
                    if info.coins > 0 { HStack(spacing: 5) { CoinIcon(size: 14); Text(Fmt.int(info.coins)) } }
                    if info.gems > 0 { HStack(spacing: 5) { GemIcon(size: 13); Text(Fmt.int(info.gems)) } }
                    if !info.cosmetics.isEmpty {
                        Label(info.cosmetics.map(cosName).joined(separator: ", "), systemImage: "paintbrush.fill").lineLimit(2)
                    }
                }
                .font(Theme.body(12)).foregroundStyle(.white.opacity(0.85))
            }
            Spacer(minLength: 4)
            PriceButton(id: info.id, fallback: info.usdPrice, store: store, owned: owned)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LinearGradient(colors: [accent.opacity(0.35), Theme.panel], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(accent.opacity(0.55), lineWidth: 1))
    }
    private var accent: Color {
        switch info.id {
        case Products.bundleStarter: return Theme.gem
        case Products.bundleSports: return Theme.good
        case Products.bundleGarage: return Theme.rush
        default: return Theme.gold
        }
    }
}

struct GemCard: View {
    let info: ProductInfo
    @ObservedObject var store: StoreManager
    private var gemStack: Int { min(4, 1 + info.gems / 600) }
    private func gemX(_ i: Int) -> CGFloat {
        let spread: CGFloat = CGFloat(min(3, info.gems / 600)) * 5
        return CGFloat(i) * 10 - spread
    }
    private func gemY(_ i: Int) -> CGFloat { i % 2 == 0 ? 0 : -6 }
    private var bonusPercent: Int {
        let price: Double = Double(info.usdPrice) ?? 1
        let perDollar: Double = Double(info.gems) / price
        return Int((perDollar / 101 - 1) * 100)
    }
    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                ForEach(0..<gemStack, id: \.self) { i in
                    GemIcon(size: 30).offset(x: gemX(i), y: gemY(i))
                }
            }
            .frame(height: 40)
            Text(Fmt.int(info.gems)).font(Theme.digits(24)).foregroundStyle(.white)
            if info.gems >= 550 {
                Text(L("shop.bonus", "+%d%% bonus", bonusPercent))
                    .font(Theme.title(11)).foregroundStyle(Theme.good)
            } else { Text(" ").font(Theme.title(11)) }
            PriceButton(id: info.id, fallback: info.usdPrice, store: store)
        }
        .padding(12).frame(maxWidth: .infinity).panel(16)
    }
}

struct PackRow: View {
    @EnvironmentObject var app: AppModel
    let info: ProductInfo
    @ObservedObject var store: StoreManager
    var body: some View {
        let owned = app.profile.ownedProducts.contains(info.id) || (info.removesAds && app.profile.removeAds)
        HStack(spacing: 12) {
            Image(systemName: info.removesAds ? "nosign" : "sparkles")
                .font(.system(size: 22, weight: .bold)).foregroundStyle(info.removesAds ? Theme.rush : Theme.gem)
                .frame(width: 46, height: 46).background(Circle().fill(Theme.panelHi))
            VStack(alignment: .leading, spacing: 2) {
                Text(L(info.titleKey, info.fallbackTitle)).font(Theme.title(16)).foregroundStyle(.white)
                Text(info.removesAds ? L("shop.removeads.d", "No more ads between races. Rewarded ads stay optional.")
                                     : info.cosmetics.map(cosName).joined(separator: ", "))
                    .font(Theme.body(12)).foregroundStyle(Theme.sub).lineLimit(2)
            }
            Spacer(minLength: 4)
            PriceButton(id: info.id, fallback: info.usdPrice, store: store, owned: owned)
        }
        .padding(12).panel(16)
    }
}
