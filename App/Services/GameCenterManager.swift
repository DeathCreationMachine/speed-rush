import GameKit
import SpeedRushCore

@MainActor
final class GameCenterManager: ObservableObject {
    static let shared = GameCenterManager()
    static let bestScoreBoard = "speedrush.best_score"
    static let bestDistanceBoard = "speedrush.best_distance"
    static let weeklyBoard = "speedrush.weekly_score"
    @Published var isAuthenticated = false

    func authenticate() {
        GKLocalPlayer.local.authenticateHandler = { [weak self] vc, _ in
            Task { @MainActor in
                if let vc { UIApplication.topViewController()?.present(vc, animated: true) }
                self?.isAuthenticated = GKLocalPlayer.local.isAuthenticated
                GKAccessPoint.shared.location = .topLeading
            }
        }
    }

    func setAccessPoint(visible: Bool) {
        GKAccessPoint.shared.isActive = visible && isAuthenticated
    }

    func submit(score: Int, distance: Int) {
        guard GKLocalPlayer.local.isAuthenticated else { return }
        GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local,
                                  leaderboardIDs: [Self.bestScoreBoard, Self.weeklyBoard]) { _ in }
        GKLeaderboard.submitScore(distance, context: 0, player: GKLocalPlayer.local,
                                  leaderboardIDs: [Self.bestDistanceBoard]) { _ in }
    }

    func report(profile: PlayerProfile) {
        guard GKLocalPlayer.local.isAuthenticated else { return }
        let list = Achievements.all.map { a -> GKAchievement in
            let g = GKAchievement(identifier: a.gameCenterID)
            g.percentComplete = min(100, Double(profile.achievementProgress(a)) / Double(a.target) * 100)
            g.showsCompletionBanner = true
            return g
        }
        GKAchievement.report(list) { _ in }
    }

    func showLeaderboards() {
        if GKLocalPlayer.local.isAuthenticated {
            GKAccessPoint.shared.trigger(state: .leaderboards) {}
        } else {
            authenticate()
        }
    }
}

extension UIApplication {
    static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }
            ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var vc = scene?.windows.first { $0.isKeyWindow }?.rootViewController ?? scene?.windows.first?.rootViewController
        while let p = vc?.presentedViewController { vc = p }
        return vc
    }
}
