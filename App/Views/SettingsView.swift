import SwiftUI
import SpeedRushCore

struct SettingsView: View {
    @EnvironmentObject var app: AppModel
    @ObservedObject var store: StoreManager
    var body: some View {
        ZStack {
            Theme.backdrop.ignoresSafeArea()
            VStack(spacing: 0) {
                ScreenHeader(title: L("menu.settings", "Settings"))
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        group(L("set.audio", "Audio")) {
                            slider(L("set.music", "Music"), icon: "music.note", value: Binding(get: { app.settings.music }, set: { app.settings.music = $0; app.saveSettings() }))
                            slider(L("set.sfx", "Sound effects"), icon: "speaker.wave.2.fill", value: Binding(get: { app.settings.sfx }, set: { app.settings.sfx = $0; app.saveSettings() }))
                        }
                        group(L("set.controls", "Controls")) {
                            toggle(L("set.haptics", "Haptics"), icon: "iphone.radiowaves.left.and.right", isOn: Binding(get: { app.settings.haptics }, set: { app.settings.haptics = $0; app.saveSettings() }))
                            toggle(L("set.tilt", "Tilt steering (in addition to swipes)"), icon: "gyroscope", isOn: Binding(get: { app.settings.tilt }, set: { app.settings.tilt = $0; app.saveSettings() }))
                        }
                        group(L("set.language", "Language")) {
                            HStack(spacing: 8) {
                                ForEach(AppLanguage.allCases) { lang in
                                    let on = app.settings.language == lang
                                    Button { app.settings.language = lang; app.saveSettings() } label: {
                                        Text(label(lang)).font(lang == .arabic ? .custom("Cairo-Bold", size: 15) : Theme.title(15))
                                            .foregroundStyle(on ? .black : .white).frame(maxWidth: .infinity).frame(height: 40)
                                            .background(RoundedRectangle(cornerRadius: 10).fill(on ? Theme.gold : Theme.panelHi))
                                    }
                                    .buttonStyle(PressStyle())
                                    .accessibilityIdentifier("lang_\(lang.rawValue)")
                                }
                            }
                        }
                        group(L("set.privacy", "Privacy")) {
                            toggle(L("set.analytics", "Share anonymous usage stats"), icon: "chart.bar.fill", isOn: Binding(get: { app.settings.analytics }, set: { app.settings.analytics = $0; app.saveSettings() }))
                            row(L("set.ad_privacy", "Ad privacy choices"), icon: "hand.raised.fill") {
                                if let vc = UIApplication.topViewController() { AdsManager.shared.showPrivacyOptions(from: vc) }
                            }
                            row(L("legal.privacy", "Privacy Policy"), icon: "lock.shield.fill") { UIApplication.shared.open(Links.privacy) }
                            row(L("legal.terms", "Terms of Use"), icon: "doc.text.fill") { UIApplication.shared.open(Links.terms) }
                        }
                        group(L("set.account", "Purchases & support")) {
                            row(L("shop.restore", "Restore purchases"), icon: "arrow.clockwise") { Task { await store.restore() } }
                            row(L("set.leaderboards", "Game Center leaderboards"), icon: "trophy.fill") { app.gameCenter.showLeaderboards() }
                            row(L("set.support", "Contact support"), icon: "envelope.fill") { UIApplication.shared.open(Links.mail) }
                        }
                        VStack(spacing: 4) {
                            Text("Speed Rush \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")")
                            Text("© SQUiDSAiF")
                        }
                        .font(Theme.body(12)).foregroundStyle(Theme.sub).padding(.top, 6)
                    }
                    .padding(.horizontal, 16).padding(.bottom, 30)
                }
            }
        }
        .alert(item: $store.message) { m in
            Alert(title: Text(m.title), message: Text(m.body), dismissButton: .default(Text(L("common.ok", "OK"))))
        }
    }

    private func label(_ l: AppLanguage) -> String {
        switch l { case .system: return L("set.lang_system", "System"); case .english: return "English"; case .arabic: return "العربية" }
    }

    private func group<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased()).font(Theme.title(12)).foregroundStyle(Theme.sub)
            VStack(spacing: 12) { content() }.padding(14).panel(16)
        }
    }

    private func slider(_ t: String, icon: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(t, systemImage: icon).font(Theme.body(15)).foregroundStyle(.white)
                Spacer()
                Text("\(Int(value.wrappedValue * 100))%").font(Theme.digits(13)).foregroundStyle(Theme.sub)
            }
            Slider(value: value, in: 0...1).tint(Theme.rush)
        }
    }

    private func toggle(_ t: String, icon: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) { Label(t, systemImage: icon).font(Theme.body(15)).foregroundStyle(.white) }.tint(Theme.rush)
    }

    private func row(_ t: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Label(t, systemImage: icon).font(Theme.body(15)).foregroundStyle(.white)
                Spacer()
                Image(systemName: Lang.isArabic ? "chevron.left" : "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.sub)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
