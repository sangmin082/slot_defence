import Foundation
import SlotDefenseCore
import TelemetryDeck

/// 익명 사용 통계 (TelemetryDeck). 사용자를 식별하지 않고 추적(ATT)도 하지 않는다.
/// App ID 가 비어 있으면(아직 가입 전) 아무것도 보내지 않는다. Debug 빌드는 SDK 가 테스트 모드로 보낸다.
@MainActor
enum Analytics {
    private static var started = false

    static func start(enabled: Bool) {
        guard enabled, !started else { return }
        let appID = (Bundle.main.object(forInfoDictionaryKey: "TelemetryDeckAppID") as? String ?? "")
            .trimmingCharacters(in: .whitespaces)
        guard !appID.isEmpty, !appID.hasPrefix("$(") else { return }
        TelemetryDeck.initialize(config: TelemetryDeck.Config(appID: appID))
        started = true
    }

    static func signal(_ name: String, _ parameters: [String: String] = [:]) {
        guard started else { return }
        TelemetryDeck.signal(name, parameters: parameters)
    }

    /// 판이 끝났을 때: 어디서 막히고 무엇을 하는지 보기 위한 최소 정보
    static func battleFinished(mode: StageMode, victory: Bool, stars: Int, waves: Int, seconds: Double) {
        var params = ["victory": victory ? "1" : "0", "waves": "\(waves)", "seconds": "\(Int(seconds))"]
        switch mode {
        case .campaign(let chapter, let stage):
            params["mode"] = "campaign"
            params["stage"] = "\(chapter)-\(stage)"
            params["stars"] = "\(stars)"
        case .endless: params["mode"] = "endless"
        case .daily: params["mode"] = "daily"
        case .event(let week): params["mode"] = "event"; params["week"] = "\(week)"
        case .bossRush: params["mode"] = "bossRush"
        }
        signal("battle.finished", params)
    }
}
