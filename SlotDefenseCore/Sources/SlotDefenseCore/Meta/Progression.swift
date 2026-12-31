/// 스테이지를 끝냈을 때 받는 것
public struct RewardSummary: Equatable, Sendable {
    public var gems = 0
    public var firstClear = false
    public var newStars = 0
    public var mythicUnlocked: String?
    public var chapterUnlocked: Int?
    public var endlessUnlocked = false
    public var newBest = false
    /// 이번 판에 받은 주간 이벤트 마일스톤 웨이브
    public var eventMilestones: [Int] = []
    /// 이번 판에 새로 받은 한정 이벤트 스킨
    public var eventSkins: [String] = []

    public init() {}
}

public enum UpgradeError: Error, Equatable, Sendable {
    case maxLevel
    case notEnoughGems
}

/// 메타 성장: 스테이지 잠금·별·보석·강화·신화 해금·일일 미션·데일리 챌린지.
/// SaveData 를 바꾸는 규칙은 모두 여기에 있다 (UI 는 호출만).
public struct Progression: Sendable {
    public let data: GameData
    public var save: SaveData

    public init(data: GameData, save: SaveData) {
        self.data = data
        self.save = save
    }

    public static func key(_ chapter: Int, _ stage: Int) -> String { "\(chapter)-\(stage)" }

    // MARK: - 스테이지

    public func stars(_ chapter: Int, _ stage: Int) -> Int { save.stars[Self.key(chapter, stage)] ?? 0 }
    public func isCleared(_ chapter: Int, _ stage: Int) -> Bool { stars(chapter, stage) > 0 }

    public func isUnlocked(_ chapter: Int, _ stage: Int) -> Bool {
        guard chapter >= 1, chapter <= data.chapterCount, stage >= 1, stage <= data.stagesPerChapter else {
            return false
        }
        if chapter == 1 && stage == 1 { return true }
        if stage > 1 { return isCleared(chapter, stage - 1) }
        return isCleared(chapter - 1, data.stagesPerChapter)
    }

    public func isChapterCleared(_ chapter: Int) -> Bool { isCleared(chapter, data.stagesPerChapter) }

    public func chapterStars(_ chapter: Int) -> Int {
        (1...data.stagesPerChapter).reduce(0) { $0 + stars(chapter, $1) }
    }

    public var totalStars: Int { save.stars.values.reduce(0, +) }

    /// 다음에 할 스테이지 (전부 깼으면 마지막)
    public var nextStage: (chapter: Int, stage: Int) {
        for chapter in 1...data.chapterCount {
            for stage in 1...data.stagesPerChapter where !isCleared(chapter, stage) {
                return (chapter, stage)
            }
        }
        return (data.chapterCount, data.stagesPerChapter)
    }

    public var highestClearedChapter: Int {
        (1...data.chapterCount).last { isChapterCleared($0) } ?? 0
    }

    public var unlockedMythics: [String] {
        let cleared = highestClearedChapter
        return data.mythicUnits.filter { ($0.unlockChapter ?? Int.max) <= cleared }.map(\.id)
    }

    public var isEndlessUnlocked: Bool { isChapterCleared(data.stages.endlessUnlockChapter) }
    public var isDailyUnlocked: Bool { isChapterCleared(1) }
    public var isBossRushUnlocked: Bool {
        guard let rush = data.stages.bossRush else { return false }
        return isChapterCleared(rush.unlockChapter)
    }

    // MARK: - 강화

    public func unitLevel(_ unitId: String) -> Int { max(1, save.unitLevels[unitId] ?? 1) }

    public func unitUpgradeCost(_ unitId: String) -> Int? {
        let params = data.upgrades.unit
        let level = unitLevel(unitId)
        guard level < params.maxLevel else { return nil }
        return Int((params.costBase * ipow(params.costGrowth, Double(level - 1))).rounded())
    }

    public func unitDamageMultiplier(_ unitId: String) -> Double {
        let awaken = (data.upgrades.unit.awakening?.damagePerStage ?? 0) * Double(awakenStage(unitId))
        return 1 + data.upgrades.unit.damagePerLevel * Double(unitLevel(unitId) - 1) + awaken
    }

    public func unitSpeedMultiplier(_ unitId: String) -> Double {
        let awaken = (data.upgrades.unit.awakening?.speedPerStage ?? 0) * Double(awakenStage(unitId))
        return 1 + data.upgrades.unit.speedPerLevel * Double(unitLevel(unitId) - 1) + awaken
    }

    // MARK: 각성 (최대 레벨 이후)

    public func awakenStage(_ unitId: String) -> Int { save.awakenings[unitId] ?? 0 }

    public var maxAwakenStage: Int { data.upgrades.unit.awakening?.costs.count ?? 0 }

    /// 다음 각성 비용. 최대 레벨 전이거나 다 각성했으면 nil
    public func awakenCost(_ unitId: String) -> Int? {
        guard let params = data.upgrades.unit.awakening, unitLevel(unitId) >= data.upgrades.unit.maxLevel else { return nil }
        let stage = awakenStage(unitId)
        return stage < params.costs.count ? params.costs[stage] : nil
    }

    public mutating func awaken(_ unitId: String) throws {
        guard let cost = awakenCost(unitId) else { throw UpgradeError.maxLevel }
        guard save.gems >= cost else { throw UpgradeError.notEnoughGems }
        save.gems -= cost
        save.awakenings[unitId] = awakenStage(unitId) + 1
        addMission(.gemsSpent, cost)
    }

    public mutating func upgradeUnit(_ unitId: String) throws {
        guard let cost = unitUpgradeCost(unitId) else { throw UpgradeError.maxLevel }
        guard save.gems >= cost else { throw UpgradeError.notEnoughGems }
        save.gems -= cost
        save.unitLevels[unitId] = unitLevel(unitId) + 1
        addMission(.gemsSpent, cost)
    }

    public func slotParams(_ kind: SlotUpgradeKind) -> SlotUpgradeParams? {
        data.upgrades.slot.first { $0.id == kind }
    }

    public func slotLevel(_ kind: SlotUpgradeKind) -> Int { save.slotLevels[kind.rawValue] ?? 0 }

    public func slotValue(_ kind: SlotUpgradeKind, level: Int? = nil) -> Int {
        guard let params = slotParams(kind) else { return 0 }
        return Int((params.valuePerLevel * Double(level ?? slotLevel(kind))).rounded(.down))
    }

    public func slotUpgradeCost(_ kind: SlotUpgradeKind) -> Int? {
        guard let params = slotParams(kind) else { return nil }
        let level = slotLevel(kind)
        guard level < params.maxLevel else { return nil }
        return Int((params.costBase * ipow(params.costGrowth, Double(level))).rounded())
    }

    public mutating func upgradeSlot(_ kind: SlotUpgradeKind) throws {
        guard let cost = slotUpgradeCost(kind) else { throw UpgradeError.maxLevel }
        guard save.gems >= cost else { throw UpgradeError.notEnoughGems }
        save.gems -= cost
        save.slotLevels[kind.rawValue] = slotLevel(kind) + 1
        addMission(.gemsSpent, cost)
    }

    /// 전투에 들어가는 강화 효과
    public func modifiers(for stage: StageDefinition, adsRemoved: Bool = false) -> BattleModifiers {
        var modifiers = BattleModifiers()
        for unit in data.units {
            modifiers.unitDamage[unit.id] = unitDamageMultiplier(unit.id)
            modifiers.unitSpeed[unit.id] = unitSpeedMultiplier(unit.id)
        }
        modifiers.startGoldBonus = slotValue(.startGold)
        modifiers.spinDiscount = slotValue(.spinDiscount)
        modifiers.pityReduce = slotValue(.pityReduce)
        modifiers.coinBonus = slotValue(.coinBonus)
        modifiers.unlockedMythics = unlockedMythics
        modifiers.holdUnlocked = stage.isEndless || stage.chapter >= data.rules.holdUnlockChapter
        if case .event(let week) = stage.mode, let event = data.events.event(week: week) {
            applyEvent(event, to: &modifiers)
        }
        if case .campaign(1, 1) = stage.mode, !isCleared(1, 1) {
            modifiers.tutorialFirstSpin = true
        }
        return modifiers
    }

    // MARK: - 결과 기록

    public mutating func recordCampaign(chapter: Int, stage: Int, victory: Bool, stars newStars: Int,
                                        stats: BattleStats) -> RewardSummary {
        var reward = RewardSummary()
        recordTotals(stats, victory: victory)
        save.lastPlayedChapter = chapter
        guard victory else { return reward }
        let gems = data.upgrades.gems
        let key = Self.key(chapter, stage)
        let old = save.stars[key] ?? 0
        let mythicsBefore = Set(unlockedMythics)
        let endlessBefore = isEndlessUnlocked
        if old == 0 {
            reward.firstClear = true
            reward.gems += gems.firstClearBase + gems.firstClearPerChapter * (chapter - 1)
            if StageGenerator(data: data).isBossStage(stage) { reward.gems += gems.bossStageBonus }
        }
        if newStars > old {
            reward.newStars = newStars - old
            reward.gems += reward.newStars * gems.perNewStar
            save.stars[key] = newStars
        }
        save.gems += reward.gems
        addMission(.stageClears, 1)
        reward.mythicUnlocked = unlockedMythics.first { !mythicsBefore.contains($0) }
        if reward.firstClear && stage == data.stagesPerChapter && chapter < data.chapterCount {
            reward.chapterUnlocked = chapter + 1
        }
        reward.endlessUnlocked = !endlessBefore && isEndlessUnlocked
        return reward
    }

    public mutating func recordEndless(stats: BattleStats) -> RewardSummary {
        var reward = RewardSummary()
        recordTotals(stats, victory: false)
        let wave = stats.wavesCleared
        reward.gems = Int(Double(wave) * data.upgrades.gems.endlessPerWave)
        if wave > save.endlessBestWave {
            save.endlessBestWave = wave
            reward.newBest = true
        }
        save.gems += reward.gems
        return reward
    }

    /// 보스 러시: 웨이브마다 보스가 하나씩이므로 깬 웨이브 수 = 쓰러뜨린 보스 수
    public mutating func recordBossRush(stats: BattleStats) -> RewardSummary {
        var reward = RewardSummary()
        recordTotals(stats, victory: false)
        let bosses = stats.wavesCleared
        reward.gems = Int(Double(bosses) * (data.stages.bossRush?.gemsPerBoss ?? 0))
        if bosses > save.bossRushBest {
            save.bossRushBest = bosses
            reward.newBest = true
        }
        save.gems += reward.gems
        return reward
    }

    public mutating func recordDaily(day: Int, stats: BattleStats) -> RewardSummary {
        var reward = RewardSummary()
        recordTotals(stats, victory: false)
        let wave = stats.wavesCleared
        reward.gems = Int(Double(wave) * data.upgrades.gems.dailyChallengePerWave)
        if save.daily.day != day { save.daily = DailyChallengeState(); save.daily.day = day }
        if wave > save.daily.bestWave {
            save.daily.bestWave = wave
            reward.newBest = true
        }
        save.gems += reward.gems
        return reward
    }

    mutating func recordTotals(_ stats: BattleStats, victory: Bool) {
        save.totals.battles += 1
        if victory { save.totals.victories += 1 }
        save.totals.spins += stats.spins
        save.totals.kills += stats.kills
        save.totals.jackpots += stats.jackpots
        save.totals.merges += stats.merges
        save.totals.goldGoblins += stats.goldGoblinsCaught
        save.totals.fevers += stats.fevers
        save.totals.bestCombo = max(save.totals.bestCombo, stats.bestCombo)
        save.totals.blessings += stats.blessingsChosen
        for (id, count) in stats.killsByEnemy { save.codex.enemyKills[id, default: 0] += count }
        for (id, grade) in stats.bestGradeByUnit {
            save.codex.unitBestGrade[id] = max(save.codex.unitBestGrade[id] ?? 0, grade)
        }
        addMission(.spins, stats.spins)
        addMission(.triples, stats.triples)
        addMission(.jackpots, stats.jackpots)
        addMission(.merges, stats.merges)
        addMission(.kills, stats.kills)
        addMission(.mythicSummons, stats.mythicSummons)
        addMission(.holdSpins, stats.holdSpins)
        addMission(.goldGoblins, stats.goldGoblinsCaught)
        addMission(.fevers, stats.fevers)
        addMission(.blessings, stats.blessingsChosen)
        addMission(.bestCombo, stats.bestCombo)
    }

    // MARK: - 데일리 챌린지

    public func dailyAttemptsLeft(day: Int) -> Int {
        guard save.daily.day == day else { return 1 }
        return max(0, 1 + (save.daily.extraUnlocked ? 1 : 0) - save.daily.attempts)
    }

    public func canUnlockDailyExtra(day: Int) -> Bool {
        dailyAttemptsLeft(day: day) == 0 && !(save.daily.day == day && save.daily.extraUnlocked)
    }

    public mutating func startDailyAttempt(day: Int) -> Bool {
        if save.daily.day != day { save.daily = DailyChallengeState(); save.daily.day = day }
        guard dailyAttemptsLeft(day: day) > 0 else { return false }
        save.daily.attempts += 1
        return true
    }

    public mutating func unlockDailyExtra(day: Int) {
        if save.daily.day != day { save.daily = DailyChallengeState(); save.daily.day = day }
        save.daily.extraUnlocked = true
    }

    // MARK: - 출석 보상

    /// 오늘 받을 출석 보상 (이미 받았으면 nil)
    public func checkInReward(day: Int) -> (dayIndex: Int, gems: Int)? {
        let gems = data.features.checkIn.gems
        guard !gems.isEmpty, save.checkIn.lastDay != day else { return nil }
        let index = save.checkIn.claimed % gems.count
        return (index, gems[index])
    }

    @discardableResult
    public mutating func claimCheckIn(day: Int) -> Int {
        guard let reward = checkInReward(day: day) else { return 0 }
        save.checkIn.lastDay = day
        save.checkIn.claimed += 1
        save.gems += reward.gems
        return reward.gems
    }

    // MARK: - 무료 보석 (광고)

    public func freeGemAdsLeft(day: Int) -> Int {
        max(0, data.upgrades.gems.freeGemsAdPerDay - save.freeGemAds.value(on: day))
    }

    public mutating func grantFreeGems(day: Int) -> Int {
        guard freeGemAdsLeft(day: day) > 0 else { return 0 }
        save.freeGemAds.add(on: day)
        save.gems += data.upgrades.gems.freeGemsAd
        return data.upgrades.gems.freeGemsAd
    }

    public mutating func addGems(_ amount: Int) {
        save.gems += max(0, amount)
    }

    // MARK: - 일일 미션

    /// 날짜가 바뀌었으면 오늘의 미션을 뽑는다 (날짜 시드라 모든 유저가 같은 미션)
    public mutating func refreshMissions(day: Int) {
        guard save.missions.day != day || save.missions.entries.isEmpty else { return }
        var rng = SeededRandom(seed: UInt64(day) &* 0x9E37_79B9)
        var pool = data.missions.pool
        var picked: [MissionProgress] = []
        var kinds = Set<MissionKind>()
        while picked.count < data.missions.dailyCount, !pool.isEmpty {
            let mission = pool.remove(at: rng.nextInt(pool.count))
            if kinds.contains(mission.kind) { continue }
            kinds.insert(mission.kind)
            picked.append(MissionProgress(id: mission.id))
        }
        save.missions = MissionState()
        save.missions.day = day
        save.missions.entries = picked
    }

    public func mission(_ id: String) -> MissionDef? { data.missions.pool.first { $0.id == id } }

    public mutating func addMission(_ kind: MissionKind, _ amount: Int) {
        guard amount > 0 else { return }
        for index in save.missions.entries.indices {
            guard let def = mission(save.missions.entries[index].id), def.kind == kind else { continue }
            let current = save.missions.entries[index].progress
            // 최고 기록형 미션은 더하지 않고 한 판의 최고값으로 센다
            let next = kind == .bestCombo ? max(current, amount) : current + amount
            save.missions.entries[index].progress = min(def.target, next)
        }
    }

    public func isMissionComplete(_ entry: MissionProgress) -> Bool {
        guard let def = mission(entry.id) else { return false }
        return entry.progress >= def.target
    }

    @discardableResult
    public mutating func claimMission(_ id: String) -> Int {
        guard let index = save.missions.entries.firstIndex(where: { $0.id == id }),
              let def = mission(id), !save.missions.entries[index].claimed,
              save.missions.entries[index].progress >= def.target else { return 0 }
        save.missions.entries[index].claimed = true
        save.gems += def.reward
        return def.reward
    }

    public var unclaimedMissionCount: Int {
        save.missions.entries.filter { !$0.claimed && isMissionComplete($0) }.count
    }
}
