import Foundation
import SlotDefenseCore
import StoreKit
import SwiftUI

enum Route: Equatable {
    case lobby
    case stageMap
    case upgrade
    case shop
    case missions
    case settings
    case codex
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
    /// 스크린샷 모드: 도감을 이 탭으로 연다
    var demoCodexTab: Int?
    /// 스크린샷 모드: 로비에서 이벤트 창을 띄운다
    var demoEventSheet = false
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
        ArtName.skins = save.equippedSkins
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
        ArtName.skins = progression.save.equippedSkins
        guard screenshot == nil else { return }
        progression.save.modifiedAt = Date().timeIntervalSince1970
        SaveManager.save(progression.save)
        CloudSync.shared.push(progression.save)
    }

    /// iCloud 의 저장과 합친다 (다른 기기에서 한 진행을 가져온다)
    func mergeCloud(_ remote: SaveData) {
        guard screenshot == nil else { return }
        if case .battle = route {
            // 전투 중에는 건드리지 않고, 결과를 저장할 때 합쳐진다
            return
        }
        let merged = progression.save.merged(with: remote)
        guard merged != progression.save else { return }
        let gainedStars = merged.stars.values.reduce(0, +) > progression.save.stars.values.reduce(0, +)
        progression.save = merged
        ArtName.skins = merged.equippedSkins
        SaveManager.save(merged)
        applySettings()
        selectedChapter = min(data.chapterCount, max(1, progression.nextStage.chapter))
        if gainedStars { showToast(String(localized: "iCloud 에서 진행 상황을 가져왔어요")) }
    }

    /// 진행 상황 초기화 (iCloud 의 기록도 함께 초기화된다)
    func resetProgress() {
        let adsRemoved = progression.save.adsRemoved
        let generation = progression.save.resetGeneration + 1
        mutate { progression in
            progression.save = SaveData()
            progression.save.adsRemoved = adsRemoved
            progression.save.resetGeneration = generation
            progression.refreshMissions(day: today)
        }
        CloudSync.shared.flush()
        selectedChapter = 1
        go(.lobby)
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
        if screenshot == nil {
            let cloud = CloudSync.shared
            cloud.onRemoteChange = { [weak self] remote in self?.mergeCloud(remote) }
            cloud.start()
            if let remote = cloud.remote() { mergeCloud(remote) }
        }
        mutate { $0.refreshMissions(day: today) }
        let iap = IAPManager.shared
        iap.onEntitlementChange = { [weak self] owned in
            Task { @MainActor in self?.applyEntitlements(owned) }
        }
        iap.start(cachedAdsRemoved: progression.save.adsRemoved)
        AdManager.shared.adsRemoved = progression.save.adsRemoved
        AdManager.shared.disabled = screenshot != nil
        AdManager.shared.start()
        if screenshot == nil { GameCenterManager.shared.authenticate() }
        Analytics.start(enabled: screenshot == nil)
        AudioManager.shared.playMusic(.lobby)
        if let screenshot { screenshot.apply(to: self) }
    }

    /// 스토어 구매 상태 반영. 스킨 팩은 받기만 한다 (오프라인·로그아웃 때 빈 목록으로 지우지 않게)
    func applyEntitlements(_ owned: Set<String>) {
        setAdsRemoved(owned.contains(IAPManager.removeAdsID))
        if owned.contains(IAPManager.skinPackID) {
            var changed = false
            mutate { changed = $0.setPack(IAPManager.skinPackID, owned: true) }
            if changed { checkAchievements() }
        }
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

    /// 보스 러시: 매 웨이브 보스. 쓰러뜨린 보스 수로 겨룬다
    func startBossRush() {
        guard progression.isBossRushUnlocked,
              let stage = generator.bossRush(seed: UInt64.random(in: 1...UInt64.max)) else { return }
        go(.battle(BattleConfig(stage: stage, seed: UInt64.random(in: 1...UInt64.max))))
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

    /// 이번 주 번호 (월요일 0시 기준, 기기 현지 시간)
    var currentWeek: Int { EventTable.weekIndex(for: Date()) }

    var currentEvent: EventDef? { data.events.event(week: currentWeek) }

    private func isBossBattle(_ stage: StageDefinition) -> Bool {
        if case .campaign(_, let number) = stage.mode { return generator.isBossStage(number) }
        return false
    }

    /// 딥 링크 (slotdefense://event — App Store 앱 내 이벤트에서 연다)
    func open(_ url: URL) {
        guard url.scheme == "slotdefense" else { return }
        if case .battle = route { return }
        switch url.host {
        case "event":
            if progression.isEventUnlocked { startEvent() } else { go(.lobby) }
        case "codex": go(.codex)
        default: go(.lobby)
        }
    }

    /// 주간 이벤트: 무한처럼 끝없이, 이번 주 규칙으로
    func startEvent() {
        guard progression.isEventUnlocked,
              let stage = generator.event(week: currentWeek, seed: UInt64.random(in: 1...UInt64.max)) else { return }
        go(.battle(BattleConfig(stage: stage, seed: UInt64.random(in: 1...UInt64.max))))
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
            case .event(let week):
                reward = progression.recordEvent(week: week, stats: battle.stats)
            case .bossRush:
                reward = progression.recordBossRush(stats: battle.stats)
            }
            if battle.freeSpinsUsed > battle.rules.freeSpinsPerStage {
                progression.save.adFreeSpins.add(on: today)
            }
        }
        switch battle.stage.mode {
        case .endless: GameCenterManager.shared.submit(progression.save.endlessBestWave, to: .endless)
        case .daily:
            GameCenterManager.shared.submit(battle.stats.wavesCleared, to: .daily)
            GameCenterManager.shared.submit(battle.stats.wavesCleared, to: .dailySeed)
        case .bossRush: GameCenterManager.shared.submit(progression.save.bossRushBest, to: .bossRush)
        case .event: GameCenterManager.shared.submit(battle.stats.wavesCleared, to: .event)
        default: break
        }
        if victory { AudioManager.shared.play(.win) } else { AudioManager.shared.play(.lose) }
        if screenshot == nil, progression.shouldRequestReview(day: today, reward: reward, bossStage: isBossBattle(battle.stage)) {
            reviewPending = true
        }
        checkAchievements()
        Analytics.battleFinished(mode: battle.stage.mode, victory: victory, stars: stars,
                                 waves: battle.stats.wavesCleared, seconds: battle.time)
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

    /// 결과 화면을 닫을 때: 전면 광고 규칙 확인 → 튜토리얼 완료 기록
    func leaveResult(then next: @escaping () -> Void) {
        let cleared = progression.save.stars.values.filter { $0 > 0 }.count
        AdManager.shared.stageFinished(clearedStages: cleared) { [weak self] in
            guard let self else { return }
            if !self.progression.save.tutorialDone && self.progression.isCleared(1, 1) {
                self.mutate { $0.save.tutorialDone = true }
            }
            // ATT 는 앱 시작 때 AdManager.start() 에서 묻는다
            next()
            self.afterResult()
        }
    }

    // MARK: - 업적·리뷰·알림

    /// 리뷰를 물어볼 순간이 왔다 (결과 화면을 닫은 뒤 묻는다)
    private var reviewPending = false

    /// 새로 달성한 업적을 알리고 Game Center 에 진행도를 보낸다
    func checkAchievements() {
        var fresh: [AchievementDef] = []
        mutate { fresh = $0.collectNewAchievements() }
        if let first = fresh.first {
            let more = fresh.count > 1 ? String(localized: " 외 \(fresh.count - 1)개") : ""
            showToast(String(localized: "업적 달성! \(first.localizedName)") + more)
            Haptics.success()
        }
        guard screenshot == nil else { return }
        let progress = data.achievements.map { ($0.id, progression.achievementProgress($0) * 100) }
            .filter { $0.1 > 0 }
        GameCenterManager.shared.report(progress.map { (id: $0.0, percent: $0.1) })
    }

    private func afterResult() {
        guard screenshot == nil else { return }
        if reviewPending {
            reviewPending = false
            mutate { $0.markReviewRequested(day: today) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                if let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
                    AppStore.requestReview(in: scene)
                }
            }
        } else if progression.save.totals.victories >= 3 && progression.save.settings.notifications {
            // 스테이지를 몇 개 깨서 게임이 마음에 들었을 때 알림 권한을 묻는다 (시스템이 한 번만 띄운다)
            NotificationManager.shared.requestPermissionIfNeeded()
        }
    }

    /// 앱을 떠날 때 알림을 다시 예약한다
    func appWillBackground() {
        persist()
        CloudSync.shared.flush()
        scheduleNotifications()
    }

    func scheduleNotifications() {
        guard screenshot == nil else { return }
        NotificationManager.shared.reschedule(progression: progression, enabled: progression.save.settings.notifications)
    }

    // MARK: - 스킨

    func buySkin(_ skin: SkinDef) {
        do {
            try progression.buySkin(skin.id)
            persist()
            Haptics.success()
            AudioManager.shared.play(.coin)
            showToast(String(localized: "스킨 획득! \(skin.localizedName)"))
            checkAchievements()
        } catch SkinError.notEnoughGems {
            showToast(String(localized: "보석이 부족해요"))
        } catch {}
    }

    /// 최대 레벨 유닛 각성
    func awaken(_ unit: UnitDef) {
        do {
            try progression.awaken(unit.id)
            persist()
            Haptics.success()
            AudioManager.shared.play(.jackpot)
            showToast(String(localized: "\(unit.localizedName) 각성! ★\(progression.awakenStage(unit.id))"))
            Analytics.signal("unit.awakened", ["unit": unit.id, "stage": "\(progression.awakenStage(unit.id))"])
            checkAchievements()
        } catch {}
    }

    func equipSkin(_ skin: SkinDef?, unitId: String) {
        try? progression.equipSkin(skin?.id, unitId: unitId)
        persist()
        Haptics.impact()
    }

    func showToast(_ text: String) {
        withAnimation { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            withAnimation { if self?.toast == text { self?.toast = nil } }
        }
    }
}
