import SlotDefenseCore
import SwiftUI

/// SwiftUI HUD 가 그리는 값. 바뀔 때만 발행해서 매 프레임 다시 그리지 않는다.
struct HUDState: Equatable {
    var gold = 0
    var wave = 0
    var totalWaves: Int?
    var fieldCount = 0
    var limit = 100
    var spinCost = 0
    var holdCost = 0
    var spinBlock: BattleActionError?
    var holdBlock: BattleActionError?
    var pity = 0.0
    var pityLeft = 0
    var freeSpinsLeft = 0
    var status: BattleStatus = .running
    var finalTimer: Int?
    var sealedSymbol: String?
    var waveTimer = 0
    /// 피버 게이지 (0~1, 2% 단위로 반올림해 발행 횟수를 줄인다)
    var fever = 0.0
    var isFever = false
    var synergies: [SynergyChip] = []
}

/// 조합 보너스 칩: 같은 유닛 수와 현재 보너스
struct SynergyChip: Equatable, Identifiable {
    var unitId: String
    var count: Int
    var bonus: Double
    var next: Int?
    var id: String { unitId }
}

enum TutorialStep: Int {
    case none, spin, tripleInfo, merge, drag, done
}

@MainActor
final class BattleSession: ObservableObject {
    let config: BattleConfig
    let battle: Battle
    let app: AppState
    weak var scene: BattleScene?

    @Published private(set) var hud = HUDState()
    @Published private(set) var reels: [String]
    @Published private(set) var spinning = false
    @Published private(set) var spinID = 0
    private(set) var spinStartedAt = Date.distantPast
    @Published var holdIndex: Int?
    @Published var selectedCell: Int?
    @Published private(set) var banner: String?
    /// 배너 옆 그림 (Assets 이름)
    @Published private(set) var bannerIcon: String?
    @Published private(set) var lastOutcome: SlotOutcome?
    @Published var paused = false
    @Published var speed: Double = 1
    @Published var outcome: BattleOutcome?
    @Published var showDefeatPrompt = false
    @Published var tutorial: TutorialStep = .none
    @Published private(set) var stageTip: String?
    /// 고를 축복 (비어 있지 않으면 전투가 멈춘다)
    @Published private(set) var blessingOffer: [BlessingDef] = []

    private var finished = false

    init(config: BattleConfig, app: AppState) {
        self.config = config
        self.app = app
        battle = Battle(data: app.data, stage: config.stage, modifiers: app.modifiers(for: config.stage), seed: config.seed)
        reels = battle.slot.reels
        speed = app.save.settings.battleSpeed
        if case .campaign(let chapter, let stage) = config.stage.mode {
            if chapter == 1 && stage == 1 && !app.progression.isCleared(1, 1) { tutorial = .spin }
            stageTip = Self.tip(chapter: chapter, stage: stage, app: app)
        }
        refreshHUD()
    }

    static func tip(chapter: Int, stage: Int, app: AppState) -> String? {
        guard stage == 1 || (chapter == 1 && stage <= 4) else { return nil }
        if chapter == 1 && stage == 4 { return String(localized: "같은 유닛을 3마리 이상 모으면 조합 보너스! 적을 처치해 불꽃 게이지를 채우면 피버 타임!") }
        if chapter == 1 && stage == 2 { return String(localized: "유닛을 길게 누르면 합성할 수 있는 짝이 빛나요. 필요 없는 유닛은 판매해 골드로!") }
        if chapter == 1 && stage == 3 { return String(localized: "15번 안에 3개 일치가 안 나오면 다음 스핀은 3개 일치 확정! 게이지를 확인하세요.") }
        switch app.data.chapter(chapter).feature {
        case "hold": return String(localized: "HOLD 해금! 릴 하나를 고정하고 나머지만 다시 돌릴 수 있어요 (비용 1.5배).")
        case "seven": return String(localized: "행운의 7 등장! 7 세 개가 맞으면 신화 유닛 소환!")
        case "flying": return String(localized: "비행 적 등장! 검사는 하늘의 적을 공격하지 못해요.")
        case "shield": return String(localized: "방어막 적 등장! 마법사·폭탄병의 광역 공격이 방어막에 2배 피해.")
        case "split": return String(localized: "분열 적 등장! 처치하면 작은 적 여러 마리로 나뉘어요.")
        case "regen": return String(localized: "재생 보스 등장! 체력이 계속 회복되니 화력을 모으세요.")
        case "curse": return String(localized: "심볼 저주! 일부 웨이브에서는 특정 심볼이 봉인돼요.")
        case "speed": return String(localized: "폭풍 웨이브! 몇몇 웨이브의 적이 1.5배 빨라요.")
        case "all": return String(localized: "최종 챕터: 모든 위협이 한꺼번에 몰려옵니다!")
        default: return nil
        }
    }

    // MARK: - 매 프레임 (BattleScene.update 에서 호출)

    func tick(_ dt: Double) {
        guard !paused else { return }
        battle.advance(by: dt * speed)
        refreshHUD()
        if !battle.blessingOffer.isEmpty && blessingOffer.isEmpty && battle.status == .running {
            Haptics.success()
            AudioManager.shared.play(.merge, volume: 0.7)
            selectedCell = nil
            paused = true
            withAnimation(.spring(response: 0.35)) { blessingOffer = battle.blessingOffer }
        }
        if battle.status != .running && !finished {
            handleEnd()
        }
    }

    func refreshHUD() {
        var next = HUDState()
        next.gold = battle.gold
        next.wave = battle.waveNumber
        next.totalWaves = battle.totalWaves
        next.fieldCount = battle.fieldCount
        next.limit = battle.rules.enemyLimit
        next.spinCost = battle.slot.spinCost
        next.holdCost = battle.slot.holdCost
        next.spinBlock = battle.spinBlockReason()
        next.holdBlock = battle.spinBlockReason(hold: true)
        next.pity = battle.slot.pity.progress
        next.pityLeft = max(0, battle.slot.pity.threshold - battle.slot.pity.misses)
        next.freeSpinsLeft = battle.freeSpinsLeft
        next.status = battle.status
        next.finalTimer = battle.finalTimer.map { max(0, Int($0.rounded(.up))) }
        next.sealedSymbol = battle.currentWave?.sealedSymbol
        next.waveTimer = max(0, Int(battle.waveTimer.rounded(.up)))
        next.fever = (battle.feverRatio * 50).rounded() / 50
        next.isFever = battle.isFever
        let features = battle.data.features
        next.synergies = battle.unitCounts
            .filter { $0.value >= 2 }
            .map { SynergyChip(unitId: $0.key, count: $0.value, bonus: features.synergyBonus(count: $0.value),
                               next: features.nextSynergyCount(after: $0.value)) }
            .sorted { ($0.count, $0.unitId) > ($1.count, $1.unitId) }
        if next != hud { hud = next }
    }

    // MARK: - 축복

    func chooseBlessing(_ blessing: BlessingDef) {
        guard battle.chooseBlessing(blessing.id) else { return }
        Haptics.success()
        AudioManager.shared.play(.jackpot, volume: 0.5)
        withAnimation(.easeOut(duration: 0.2)) { blessingOffer = [] }
        showBanner(String(localized: "축복: \(BlessingText.name(blessing))"), icon: "ic_blessing")
        paused = false
        refreshHUD()
    }

    /// 스크린샷 모드: 축복 선택 화면
    func debugShowBlessings(_ ids: [String]) {
        battle.debugOfferBlessings(ids)
        paused = true
        blessingOffer = battle.blessingOffer
    }

    // MARK: - 슬롯

    var isHoldUnlocked: Bool { battle.slot.holdUnlocked }

    func toggleHold(_ index: Int) {
        guard isHoldUnlocked, !spinning else { return }
        Haptics.select()
        holdIndex = holdIndex == index ? nil : index
    }

    func spin() {
        guard !spinning else { return }
        do {
            let outcome = try battle.spin(hold: holdIndex)
            startReelAnimation(outcome)
        } catch let error as BattleActionError {
            explain(error)
        } catch {}
    }

    func freeSpin() {
        guard !spinning else { return }
        do {
            let outcome = try battle.freeSpin()
            startReelAnimation(outcome)
        } catch let error as BattleActionError {
            explain(error)
        } catch {}
    }

    /// 무료 스핀 버튼: 광고 제거 구매자 보너스가 남아 있으면 광고 없이, 아니면 보상형 광고
    var freeSpinNeedsAd: Bool {
        battle.freeSpinsUsed >= battle.modifiers.bonusFreeSpins
    }

    func freeSpinWithAd() {
        guard battle.freeSpinsLeft > 0, !battle.grid.isFull else {
            if battle.grid.isFull { explain(.gridFull) }
            return
        }
        if !freeSpinNeedsAd {
            freeSpin()
            return
        }
        paused = true
        AdManager.shared.showRewarded { [weak self] earned in
            guard let self else { return }
            self.paused = false
            if earned { self.freeSpin() }
        }
    }

    private func startReelAnimation(_ outcome: SlotOutcome) {
        spinStartedAt = Date()
        spinning = true
        spinID += 1
        lastOutcome = outcome
        holdIndex = nil
        AudioManager.shared.play(.spin)
        Haptics.tap()
        if tutorial == .spin { tutorial = .tripleInfo }
        let id = spinID
        let reelsResult = outcome.reels
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) { [weak self] in
            guard let self, self.spinID == id else { return }
            self.reels = reelsResult
            self.spinning = false
            self.announce(outcome)
        }
        refreshHUD()
    }

    /// 릴이 멈출 때 (BattleScene 의 소환 연출도 같은 시점)
    private func announce(_ outcome: SlotOutcome) {
        if outcome.jackpot {
            AudioManager.shared.play(.jackpot)
            Haptics.heavyImpact()
            scene?.jackpot()
            showBanner(String(localized: "777 잭팟! 신화 소환!"), icon: "sym_seven")
        } else if outcome.isTriple {
            AudioManager.shared.play(.merge)
            Haptics.success()
            if outcome.fromPity {
                showBanner(String(localized: "천장 발동! 3개 일치 확정"))
            } else if outcome.gold > 0 && outcome.summons.isEmpty {
                showBanner(String(localized: "골드 잭팟! +\(outcome.gold)"), icon: "sym_coin")
            } else {
                showBanner(String(localized: "3개 일치! 희귀 유닛 소환"))
            }
        } else {
            AudioManager.shared.play(.reel_stop)
        }
        if outcome.gold > 0 { AudioManager.shared.play(.coin, volume: 0.7) }
        if tutorial == .tripleInfo {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in
                if self?.tutorial == .tripleInfo { self?.tutorial = .merge }
            }
        }
    }

    private func explain(_ error: BattleActionError) {
        Haptics.warning()
        AudioManager.shared.play(.error, volume: 0.6)
        switch error {
        case .notEnoughGold: showBanner(String(localized: "골드가 부족해요"))
        case .gridFull: showBanner(String(localized: "칸이 꽉 찼어요! 합성하거나 판매하세요"))
        case .holdLocked: showBanner(String(localized: "HOLD 는 챕터 2부터 쓸 수 있어요"))
        case .noFreeSpins: showBanner(String(localized: "무료 스핀을 모두 썼어요"))
        default: break
        }
    }

    /// 스크린샷 모드: 배너를 지우지 않는다
    var holdBanner = false

    func showBanner(_ text: String, icon: String? = nil) {
        withAnimation(.spring(response: 0.3)) {
            banner = text
            bannerIcon = icon
        }
        if holdBanner { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in
            withAnimation { if self?.banner == text { self?.banner = nil } }
        }
    }

    // MARK: - 그리드 (BattleScene 의 터치에서 호출)

    func select(_ cell: Int?) {
        if cell != selectedCell { Haptics.select() }
        selectedCell = cell
    }

    func drop(from: Int, onto: Int) {
        let result = battle.drop(from: from, onto: onto)
        switch result {
        case .success(let merged?):
            selectedCell = nil
            AudioManager.shared.play(.merge)
            Haptics.success()
            if merged.unit.grade >= battle.rules.maxGrade {
                showBanner(String(localized: "신화 유닛 탄생!"), icon: "fx_sparkle")
                scene?.jackpot()
            }
            if let def = battle.data.unit(merged.unit.unitId), let trait = def.activeTrait(grade: merged.unit.grade),
               merged.unit.grade == trait.minGrade {
                showBanner(String(localized: "영웅 특성 해금! \(TraitText.title(trait))"), icon: ArtName.unit(def.id))
            }
            if tutorial == .merge || tutorial == .drag { tutorial = .done }
        case .success(nil):
            selectedCell = onto
            Haptics.tap()
        case .failure(let error):
            Haptics.warning()
            switch error {
            case .notEnough: showBanner(String(localized: "같은 유닛 3개가 필요해요"))
            case .noMythicUnlocked: showBanner(String(localized: "챕터 1 보스를 물리치면 신화 합성이 열려요"))
            case .maxGrade: showBanner(String(localized: "신화 유닛은 더 합성할 수 없어요"))
            default: break
            }
        }
        refreshHUD()
    }

    func sellSelected() {
        guard let cell = selectedCell, let gold = battle.sell(cell: cell) else { return }
        selectedCell = nil
        AudioManager.shared.play(.coin, volume: 0.6)
        Haptics.tap()
        showBanner(String(localized: "판매 +\(gold) 골드"))
        refreshHUD()
    }

    func mergeableGroup(for cell: Int) -> [Int] {
        guard battle.mergeRules.canMerge(cell, in: battle.grid) else { return [] }
        return battle.mergeRules.group(of: cell, in: battle.grid)
    }

    var selectedUnit: (def: UnitDef, unit: UnitInstance, sellValue: Int, groupCount: Int)? {
        guard let cell = selectedCell, let unit = battle.grid[cell], let def = battle.data.unit(unit.unitId) else { return nil }
        return (def, unit, battle.sellValue(cell: cell) ?? 0, battle.mergeRules.group(of: cell, in: battle.grid).count)
    }

    /// 튜토리얼: 합성 가능한 그룹이 생기면 드래그 안내
    func checkTutorialMerge() {
        guard tutorial == .merge else { return }
        if !battle.mergeRules.mergeableCells(in: battle.grid).isEmpty { tutorial = .drag }
    }

    /// 스크린샷 모드: 777 잭팟 연출
    func debugShowJackpot() {
        let outcome = SlotOutcome(reels: ["seven", "seven", "seven"], resolved: ["seven", "seven", "seven"],
                                  summons: [.randomMythic], gold: 0, match: .triple, jackpot: true, fromPity: false)
        reels = outcome.reels
        lastOutcome = outcome
        holdBanner = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.scene?.jackpot(hold: true)
            self?.showBanner(String(localized: "777 잭팟! 신화 소환!"), icon: "sym_seven")
        }
    }

    // MARK: - 끝

    private func handleEnd() {
        if battle.status == .defeat && battle.canRevive && !finished {
            finished = true
            paused = true
            showDefeatPrompt = true
            Haptics.error()
            return
        }
        complete()
    }

    func revive() {
        AdManager.shared.showRewarded { [weak self] earned in
            guard let self else { return }
            if earned {
                self.battle.revive()
                self.showDefeatPrompt = false
                self.finished = false
                self.paused = false
                self.showBanner(String(localized: "부활! 적 30마리 제거 + 100 골드"))
                self.refreshHUD()
            }
        }
    }

    func giveUp() {
        showDefeatPrompt = false
        complete()
    }

    private func complete() {
        finished = true
        paused = true
        withAnimation(.spring(response: 0.4)) { outcome = app.finish(battle) }
    }

    /// 일시정지 메뉴의 "포기"
    func forfeit() {
        if battle.status == .running {
            // 무한·데일리는 지금까지의 기록으로 끝낸다
            finished = true
            paused = true
            withAnimation { outcome = app.finish(battle) }
        }
    }
}
