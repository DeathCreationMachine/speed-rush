import SwiftUI
import SpeedRushCore

struct CoinIcon: View {
    var size: CGFloat = 20
    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Color(red: 1, green: 0.88, blue: 0.4), Color(red: 0.95, green: 0.62, blue: 0.1)], startPoint: .top, endPoint: .bottom))
            Circle().stroke(Color(red: 0.75, green: 0.45, blue: 0.05), lineWidth: size * 0.08).padding(size * 0.12)
            Text("S").font(.system(size: size * 0.55, weight: .black, design: .rounded)).foregroundStyle(Color(red: 0.7, green: 0.4, blue: 0.0))
        }
        .frame(width: size, height: size)
    }
}

struct GemIcon: View {
    var size: CGFloat = 20
    var body: some View {
        Image(systemName: "diamond.fill")
            .resizable().scaledToFit()
            .foregroundStyle(LinearGradient(colors: [.white, Theme.gem, Color(red: 0.1, green: 0.45, blue: 0.95)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: size * 0.9, height: size)
            .shadow(color: Theme.gem.opacity(0.6), radius: 3)
    }
}

struct CurrencyPill: View {
    let icon: AnyView
    let value: Int
    var action: (() -> Void)? = nil
    var body: some View {
        HStack(spacing: 6) {
            icon
            Text(Fmt.compact(value)).font(Theme.digits(17)).foregroundStyle(.white)
                .lineLimit(1).fixedSize()
                .contentTransition(.numericText())
            if action != nil {
                Image(systemName: "plus").font(.system(size: 11, weight: .black)).foregroundStyle(.black)
                    .frame(width: 18, height: 18).background(Circle().fill(Theme.gold))
            }
        }
        .padding(.leading, 8).padding(.trailing, 6).frame(height: 36)
        .fixedSize(horizontal: true, vertical: false)
        .background(Capsule().fill(.black.opacity(0.45)))
        .overlay(Capsule().stroke(.white.opacity(0.1)))
        .onTapGesture { action?() }
    }
}

struct CurrencyBar: View {
    @EnvironmentObject var app: AppModel
    var body: some View {
        HStack(spacing: 8) {
            CurrencyPill(icon: AnyView(CoinIcon(size: 20)), value: app.profile.coins) { app.go(.shop) }
                .accessibilityIdentifier("coins")
            CurrencyPill(icon: AnyView(GemIcon(size: 18)), value: app.profile.gems) { app.go(.shop) }
                .accessibilityIdentifier("gems")
        }
        .environment(\.layoutDirection, .leftToRight)
        .layoutPriority(2)
    }
}

struct BigButton: View {
    let title: String
    var icon: String? = nil
    var color: LinearGradient = Theme.rushGradient
    let action: () -> Void
    var body: some View {
        Button(action: { Haptics.tap(); AudioManager.shared.play("tap", volume: 0.6); action() }) {
            HStack(spacing: 10) {
                if let icon { Image(systemName: icon).font(.system(size: 20, weight: .heavy)) }
                Text(title.uppercased()).font(Theme.display(24))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity).frame(height: 62)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(color))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(.white.opacity(0.25), lineWidth: 1))
            .shadow(color: Theme.rush.opacity(0.45), radius: 16, y: 6)
        }
        .buttonStyle(PressStyle())
    }
}

struct SecondaryButton: View {
    let title: String
    var icon: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: { Haptics.tap(); AudioManager.shared.play("tap", volume: 0.6); action() }) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.system(size: 16, weight: .bold)) }
                Text(title).font(Theme.title(17))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity).frame(height: 52)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.panelHi))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.line))
        }
        .buttonStyle(PressStyle())
    }
}

struct ScreenHeader: View {
    @EnvironmentObject var app: AppModel
    let title: String
    var body: some View {
        HStack {
            Button { app.go(.home) } label: {
                Image(systemName: Lang.isArabic ? "chevron.right" : "chevron.left").font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 44, height: 44).background(Circle().fill(Theme.panelHi))
            }
            .buttonStyle(PressStyle())
            .accessibilityIdentifier("back")
            Text(title.uppercased()).font(Theme.display(26)).foregroundStyle(.white).padding(.leading, 4)
                .lineLimit(1).minimumScaleFactor(0.55)
            Spacer()
            CurrencyBar()
        }
        .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 8)
    }
}

struct StatBar: View {
    let label: String
    let value: Double
    var compare: Double? = nil
    var body: some View {
        HStack(spacing: 10) {
            Text(label).font(Theme.body(12)).foregroundStyle(Theme.sub).frame(width: 86, alignment: .leading)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.08))
                    if let c = compare, c > value { Capsule().fill(Theme.good.opacity(0.55)).frame(width: g.size.width * c) }
                    Capsule().fill(LinearGradient(colors: [Theme.rush, Color(red: 1, green: 0.6, blue: 0.2)], startPoint: .leading, endPoint: .trailing))
                        .frame(width: g.size.width * value)
                }
            }
            .frame(height: 7)
            Text("\(Int(value * 100))").font(Theme.digits(13)).foregroundStyle(.white).frame(width: 28, alignment: .trailing)
        }
    }
}

struct ToastView: View {
    let text: String
    var body: some View {
        Text(text).font(Theme.body(15)).foregroundStyle(.white)
            .padding(.horizontal, 18).padding(.vertical, 12)
            .background(Capsule().fill(Theme.panelHi)).overlay(Capsule().stroke(Theme.rush.opacity(0.6)))
            .shadow(radius: 10)
    }
}
