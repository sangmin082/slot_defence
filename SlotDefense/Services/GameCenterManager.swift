import GameKit
import UIKit

/// Game Center 로그인·점수 제출. 실패해도 게임은 그대로 진행한다.
@MainActor
final class GameCenterManager: ObservableObject {
    static let shared = GameCenterManager()

    enum Board: String {
        case endless = "com.slotdefense.game.endless_wave"
        case daily = "com.slotdefense.game.daily_wave"
        /// 주간 이벤트 최고 웨이브 (매주 월요일 0시, 한국 시간에 새로 시작하는 반복 리더보드)
        case event = "com.slotdefense.game.event_wave"
        /// 오늘의 시드(데일리) — 매일 0시(한국 시간)에 새로 시작하는 반복 리더보드
        case dailySeed = "com.slotdefense.game.daily_seed"
        /// 보스 러시 최고 기록 (쓰러뜨린 보스 수)
        case bossRush = "com.slotdefense.game.boss_rush"
    }

    @Published private(set) var isAuthenticated = false

    func authenticate() {
        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, _ in
            Task { @MainActor in
                if let viewController, let root = UIApplication.shared.topViewController {
                    root.present(viewController, animated: true)
                }
                self?.isAuthenticated = GKLocalPlayer.local.isAuthenticated
            }
        }
    }

    func submit(_ score: Int, to board: Board) {
        guard GKLocalPlayer.local.isAuthenticated, score > 0 else { return }
        Task {
            try? await GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local,
                                                 leaderboardIDs: [board.rawValue])
        }
    }

    /// 업적 진행도 보고 (Game Center 업적 id = 번들 id + ".ach_" + 업적 id)
    func report(_ progress: [(id: String, percent: Double)]) {
        guard GKLocalPlayer.local.isAuthenticated, !progress.isEmpty else { return }
        let achievements = progress.map { item -> GKAchievement in
            let achievement = GKAchievement(identifier: "com.slotdefense.game.ach_\(item.id)")
            achievement.percentComplete = min(100, max(0, item.percent))
            achievement.showsCompletionBanner = true
            return achievement
        }
        Task { try? await GKAchievement.report(achievements) }
    }

    func showAchievements() {
        guard GKLocalPlayer.local.isAuthenticated else {
            authenticate()
            return
        }
        let controller = GKGameCenterViewController(state: .achievements)
        controller.gameCenterDelegate = GameCenterDismisser.shared
        UIApplication.shared.topViewController?.present(controller, animated: true)
    }

    func showLeaderboards(_ board: Board? = nil) {
        guard GKLocalPlayer.local.isAuthenticated else {
            authenticate()
            return
        }
        let controller = board.map {
            GKGameCenterViewController(leaderboardID: $0.rawValue, playerScope: .global, timeScope: .allTime)
        } ?? GKGameCenterViewController(state: .leaderboards)
        controller.gameCenterDelegate = GameCenterDismisser.shared
        UIApplication.shared.topViewController?.present(controller, animated: true)
    }
}

final class GameCenterDismisser: NSObject, GKGameCenterControllerDelegate {
    static let shared = GameCenterDismisser()

    func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        gameCenterViewController.dismiss(animated: true)
    }
}

extension UIApplication {
    /// 지금 화면 맨 위의 뷰 컨트롤러 (광고·Game Center 표시용)
    var topViewController: UIViewController? {
        let scenes = connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first { $0.isKeyWindow } ?? scenes.first?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}
