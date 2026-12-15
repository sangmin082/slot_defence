import Foundation
import SlotDefenseCore
import SwiftUI

enum Route: Equatable {
    case lobby
    case stageMap
    case upgrade
    case shop
    case missions
    case settings
    case battle(BattleConfig)
}

struct BattleConfig: Equatable, Identifiable {
    let id = UUID()
    var stage: StageDefinition
    var seed: UInt64
    /// 스크린샷 모드에서 미리 꾸며 둘 장면
    var demo: String? = nil

    static func == (lhs: BattleConfig, rhs: BattleConfig) -> Bool { lhs.id == rhs.id }
}

/// 결과 화면에 보여 줄 것
struct BattleOutcome: Equatable {
    var mode: StageMode
    var victory: Bool
    var stars: Int
    var reward: RewardSummary
    var stats: BattleStats
    var time: Double
    var doubled = false
}

/// 앱 전체 상태: 데이터·저장·화면 이동·전투 결과 처리
@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    let data: GameData
    let generator: StageGenerator
    @Published var progression: Progression
    @Published var route: Route = .lobby
    /// 스크린샷 모드: 강화 화면을 열면서 이 유닛의 정보 카드를 띄운다
    var demoUnitInfo: String?
    /// 스크린샷 모드: 로비에서 출석 보상 창을 띄운다
    var demoCheckIn = false
    @Published var selectedChapter = 1
    @Published var toast: String?
    let screenshot: ScreenshotMode?

    private init() {
        do {
            data = try GameData.bundled()
        } catch {
            fatalError("게임 데이터를 읽지 못했습니다: \(error)")
        }
        generator = StageGenerator(data: data)
        screenshot = ScreenshotMode.fromLaunchArguments()
        var save = screenshot != nil ? ScreenshotMode.demoSave(data: data) : SaveManager.load()
        if CommandLine.arguments.contains("-resetSave") {
            SaveManager.reset()
            save = SaveData()
        }
        progression = Progression(data: data, save: save)
        selectedChapter = min(data.chapterCount, max(1, progression.nextStage.chapter))
        applySettings()
    }

    var save: SaveData { progression.save }

    /// 오늘 날짜 키 yyyyMMdd (기기 현지 시간)
    var today: Int {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: Date())
        return (parts.year ?? 2026) * 10000 + (parts.month ?? 1) * 100 + (parts.day ?? 1)
    }


    // MARK: - 저장

    func persist() {
        guard screenshot == nil else { return }
        SaveManager.save(progression.save)
    }

    func mutate(_ change: (inout Progression) -> Void) {
        change(&progression)
        persist()
    }

    func applySettings() {
        let settings = progression.save.settings
        AudioManager.shared.soundEnabled = settings.sound
        AudioManager.shared.musicEnabled = settings.music
        Haptics.enabled = settings.haptics
    }

    func updateSettings(_ change: (inout Settings) -> Void) {
        mutate { change(&$0.save.settings) }
        applySettings()
    }

    // MARK: - 시작할 때

    func launch() {
        mutate { $0.refreshMissions(day: today) }
        let iap = IAPManager.shared
        iap.onEntitlementChange = { [weak self] removed in
            Task { @MainActor in self?.setAdsRemoved(removed) }
        }
        iap.start(cachedAdsRemoved: progression.save.adsRemoved)
        AdManager.shared.adsRemoved = progression.save.adsRemoved
        AdManager.shared.disabled = screenshot != nil
        AdManager.shared.start()
        if screenshot == nil { GameCenterManager.shared.authenticate() }
        AudioManager.shared.playMusic(.lobby)
        if let screenshot { screenshot.apply(to: self) }
    }

    func setAdsRemoved(_ removed: Bool) {
        guard progression.save.adsRemoved != removed else {
            AdManager.shared.purchaseChanged(adsRemoved: removed)
            return
        }
        mutate { $0.save.adsRemoved = removed }
        AdManager.shared.purchaseChanged(adsRemoved: removed)
    }

    // MARK: - 화면 이동

    func go(_ route: Route) {
        AudioManager.shared.play(.button, volume: 0.6)
        withAnimation(.easeInOut(duration: 0.22)) { self.route = route }
        if case .battle = route {
            AudioManager.shared.playMusic(.battle)
        } else {
            AudioManager.shared.playMusic(.lobby)
        }
    }

    func startCampaign(chapter: Int, stage: Int) {
        guard progression.isUnlocked(chapter, stage) else { return }
        let definition = generator.campaign(chapter: chapter, stage: stage)
        go(.battle(BattleConfig(stage: definition, seed: UInt64.random(in: 1...UInt64.max))))
    }

    func startEndless() {
        guard progression.isEndlessUnlocked else { return }
        go(.battle(BattleConfig(stage: generator.endless(seed: UInt64.random(in: 1...UInt64.max)),
                                seed: UInt64.random(in: 1...UInt64.max))))
    }

    /// 데일리 챌린지: 하루 1회 (+광고 1회). 날짜 시드라 모두 같은 슬롯 결과
    func startDaily() {
        var ok = false
        mutate { ok = $0.startDailyAttempt(day: today) }
        guard ok else { return }
        let parts = today
        let seed = SeededRandom.dailySeed(year: parts / 10000, month: parts / 100 % 100, day: parts % 100)
        go(.battle(BattleConfig(stage: generator.daily(seed: seed), seed: seed)))
    }

    func modifiers(for stage: StageDefinition) -> BattleModifiers {
        var modifiers = progression.modifiers(for: stage)
        // 광고 제거 구매자: 스테이지마다 무료 스핀 1회를 광고 없이 더 (하루 최대 10회)
        if progression.save.adsRemoved, progression.save.adFreeSpins.value(on: today) < 10 {
            modifiers.bonusFreeSpins = 1
        }
        return modifiers
    }

    // MARK: - 전투 결과

    func finish(_ battle: Battle) -> BattleOutcome {
        var reward = RewardSummary()
        let victory = battle.status == .victory
        let stars = battle.stars
        mutate { progression in
            switch battle.stage.mode {
            case .campaign(let chapter, let stage):
                reward = progression.recordCampaign(chapter: chapter, stage: stage, victory: victory,
                                                    stars: stars, stats: battle.stats)
            case .endless:
                reward = progression.recordEndless(stats: battle.stats)
            case .daily:
                reward = progression.recordDaily(day: today, stats: battle.stats)
            }
            if battle.freeSpinsUsed > battle.rules.freeSpinsPerStage {
                progression.save.adFreeSpins.add(on: today)
            }
        }
        switch battle.stage.mode {
        case .endless: GameCenterManager.shared.submit(progression.save.endlessBestWave, to: .endless)
        case .daily: GameCenterManager.shared.submit(battle.stats.wavesCleared, to: .daily)
        default: break
        }
        if victory { AudioManager.shared.play(.win) } else { AudioManager.shared.play(.lose) }
        return BattleOutcome(mode: battle.stage.mode, victory: victory, stars: stars, reward: reward,
                             stats: battle.stats, time: battle.time)
    }

    /// 결과 화면 "보상 2배" (광고)
    func doubleReward(_ outcome: inout BattleOutcome) {
        guard !outcome.doubled, outcome.reward.gems > 0 else { return }
        let bonus = outcome.reward.gems
        mutate { $0.addGems(bonus) }
        outcome.doubled = true
    }

    /// 결과 화면을 닫을 때: 전면 광고 규칙 확인 → 튜토리얼 직후면 ATT
    func leaveResult(then next: @escaping () -> Void) {
        let cleared = progression.save.stars.values.filter { $0 > 0 }.count
        AdManager.shared.stageFinished(clearedStages: cleared) { [weak self] in
            guard let self else { return }
            if !self.progression.save.tutorialDone && self.progression.isCleared(1, 1) {
                self.mutate { $0.save.tutorialDone = true }
            }
            if self.progression.save.tutorialDone && !self.progression.save.attPrompted {
                self.mutate { $0.save.attPrompted = true }
                AdManager.shared.requestTrackingAuthorization { next() }
            } else {
                next()
            }
        }
    }

    func showToast(_ text: String) {
        withAnimation { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            withAnimation { if self?.toast == text { self?.toast = nil } }
        }
    }
}
