import SwiftUI
import SpeedRushCore

@main
struct SpeedRushApp: App {
    @StateObject private var app = AppModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .environment(\.layoutDirection, Lang.direction)
                .environment(\.locale, Lang.locale)
                .id(app.languageVersion)
                .preferredColorScheme(.dark)
                .onAppear { app.boot() }
        }
        .onChange(of: phase) { _, p in
            switch p {
            case .background: app.save()
            case .active: app.profile.refreshDaily(now: Date())
            default: break
            }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var app: AppModel
    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()
            switch app.screen {
            case .home: HomeView().transition(.opacity)
            case .race: RaceScreen(app: app).id(app.raceID).transition(.opacity)
            case .garage: GarageView().transition(.move(edge: .trailing).combined(with: .opacity))
            case .shop: ShopView(store: app.store).transition(.move(edge: .bottom).combined(with: .opacity))
            case .missions: MissionsView().transition(.opacity)
            case .daily: DailyRewardView().transition(.opacity)
            case .settings: SettingsView(store: app.store).transition(.opacity)
            }
            if let t = app.toast {
                VStack { Spacer(); ToastView(text: t).padding(.bottom, 120) }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: t) { try? await Task.sleep(nanoseconds: 2_200_000_000); app.toast = nil }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: app.toast)
    }
}
