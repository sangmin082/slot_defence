import Foundation
import Testing
@testable import SlotDefenseCore

@Suite("LiveOps")
struct LiveOpsTests {
    func progression(_ change: (inout SaveData) -> Void = { _ in }) -> Progression {
        var save = SaveData()
        change(&save)
        return Progression(data: gameData, save: save)
    }

    func clearChapters(_ count: Int) -> (inout SaveData) -> Void {
        { save in
            for chapter in 1...count {
                for stage in 1...gameData.stagesPerChapter { save.stars["\(chapter)-\(stage)"] = 3 }
            }
        }
    }

    // MARK: 데이터

    @Test func newDataLoads() {
        #expect(gameData.achievements.count >= 20)
        #expect(gameData.events.events.count >= 4)
        #expect(gameData.skins.count >= 8)
        #expect(gameData.unit("storm")?.role == .mythicChain)
        #expect(gameData.unit("dragoon")?.role == .mythicPierce)
        for id in ["knight", "wisp", "scarab"] { #expect(gameData.enemy(id) != nil) }
        // 도감 업적 목표 = 적 종류 수
        let codex = gameData.achievements.first { $0.metric == .enemiesDiscovered }
        #expect(codex?.target == gameData.enemies.count)
        let mythics = gameData.achievements.first { $0.id == "mythic_all" }
        #expect(mythics?.target == gameData.mythicUnits.count)
    }

    // MARK: 업적

    @Test func achievementsUnlockOnce() {
        var p = progression(clearChapters(1))
        let first = p.collectNewAchievements().map(\.id)
        #expect(first.contains("first_clear"))
        #expect(first.contains("chapter_1"))
        #expect(!first.contains("chapter_3"))
        #expect(p.collectNewAchievements().isEmpty)
        #expect(p.save.achievements.contains("first_clear"))
    }

    @Test func achievementProgressIsFractional() throws {
        let def = try #require(gameData.achievement("stars_100"))
        let p = progression { $0.stars = ["1-1": 3, "1-2": 2] }
        #expect(abs(p.achievementProgress(def) - 0.05) < 1e-9)
    }

    @Test func totalsTrackFeatureStats() {
        var p = progression()
        var stats = BattleStats()
        stats.goldGoblinsCaught = 2
        stats.fevers = 3
        stats.bestCombo = 40
        stats.killsByEnemy = ["goblin": 5, "wolf": 1]
        stats.bestGradeByUnit = ["sword": 3]
        _ = p.recordEndless(stats: stats)
        stats.bestCombo = 10
        _ = p.recordEndless(stats: stats)
        #expect(p.save.totals.goldGoblins == 4)
        #expect(p.save.totals.fevers == 6)
        #expect(p.save.totals.bestCombo == 40)
        #expect(p.save.codex.enemyKills["goblin"] == 10)
        #expect(p.discoveredEnemies == ["goblin", "wolf"])
        #expect(p.save.codex.unitBestGrade["sword"] == 3)
    }

    // MARK: 리뷰 요청

    @Test func reviewOnlyAtHappyMomentsAndRarely() {
        var reward = RewardSummary()
        reward.firstClear = true
        let early = progression { $0.totals.victories = 2 }
        #expect(!early.shouldRequestReview(day: 20270101, reward: reward, bossStage: true))
        var p = progression { $0.totals.victories = 10 }
        #expect(!p.shouldRequestReview(day: 20270101, reward: reward, bossStage: false))
        #expect(p.shouldRequestReview(day: 20270101, reward: reward, bossStage: true))
        p.markReviewRequested(day: 20270101)
        // 쿨다운 안에는 다시 묻지 않는다
        #expect(!p.shouldRequestReview(day: 20270201, reward: reward, bossStage: true))
        let cooldown = gameData.features.review.cooldownDays
        #expect(p.shouldRequestReview(day: 20270101 + 0, reward: reward, bossStage: true) == false)
        #expect(dayOrdinal(20270302) - dayOrdinal(20270101) == 60)
        if cooldown <= 60 { #expect(p.shouldRequestReview(day: 20270302, reward: reward, bossStage: true)) }
        p.save.review.count = gameData.features.review.maxPrompts
        #expect(!p.shouldRequestReview(day: 20280101, reward: reward, bossStage: true))
    }

    @Test func dayOrdinalMatchesCalendar() {
        #expect(dayOrdinal(19700101) == 0)
        #expect(dayOrdinal(20000301) - dayOrdinal(20000228) == 2) // 윤년
        #expect(dayOrdinal(20270101) - dayOrdinal(20261231) == 1)
    }

    // MARK: 알림

    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int) -> Date {
        var c = DateComponents(); c.year = y; c.month = m; c.day = d; c.hour = h
        return utc.date(from: c)!
    }
    var utc: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }

    @Test func notificationsScheduleCheckInAndComeback() throws {
        let now = date(2027, 1, 6, 10)
        let p = progression()
        let plan = p.plannedNotifications(now: now, calendar: utc)
        let checkIn = try #require(plan.first { $0.kind == .checkIn })
        // 오늘 아직 안 받았고 19시 전 → 오늘 19시
        #expect(checkIn.date == date(2027, 1, 6, 19))
        #expect(plan.contains { $0.id == "comeback3" && $0.date == date(2027, 1, 9, 19) })
        #expect(plan.contains { $0.id == "comeback7" })
        // 이벤트가 아직 안 열렸으면 주간 알림 없음
        #expect(!plan.contains { $0.kind == .weeklyEvent })
        #expect(plan.allSatisfy { $0.date > now })
    }

    @Test func checkInNotificationMovesToTomorrowWhenClaimed() throws {
        let now = date(2027, 1, 6, 10)
        let p = progression { save in
            save.checkIn.lastDay = 20270106
            save.checkIn.claimed = 1
            for stage in 1...gameData.stagesPerChapter { save.stars["1-\(stage)"] = 1 }
        }
        let plan = p.plannedNotifications(now: now, calendar: utc)
        let checkIn = try #require(plan.first { $0.kind == .checkIn })
        #expect(checkIn.date == date(2027, 1, 7, 19))
        #expect(checkIn.value == gameData.features.checkIn.gems[1])
        let weekly = try #require(plan.first { $0.kind == .weeklyEvent })
        // 2027-01-06 은 수요일 → 다음 월요일 2027-01-11
        #expect(weekly.date == date(2027, 1, 11, gameData.features.notifications.weeklyEventHour))
    }

    // MARK: 주간 이벤트

    @Test func weekIndexRotatesOnMondays() {
        #expect(EventTable.weekIndex(for: date(2026, 12, 28, 1), calendar: utc) == 0)
        #expect(EventTable.weekIndex(for: date(2027, 1, 3, 23), calendar: utc) == 0)
        #expect(EventTable.weekIndex(for: date(2027, 1, 4, 0), calendar: utc) == 1)
        #expect(EventTable.weekIndex(for: date(2026, 12, 27, 12), calendar: utc) == -1)
        let events = gameData.events
        #expect(events.event(week: 0)?.id != events.event(week: 1)?.id)
        let cycle = events.events.filter { !$0.isLimited }.count
        #expect(events.event(week: cycle * 2)?.id == events.event(week: 0)?.id)
        #expect(events.event(week: -1) != nil)
    }

    @Test func eventStageUsesEventRules() throws {
        let generator = StageGenerator(data: gameData)
        let week = gameData.events.events.firstIndex { $0.id == "speedWeek" }!
        let stage = try #require(generator.event(week: week, seed: 5))
        let event = try #require(gameData.events.event(week: week))
        let wave = generator.endlessWave(1, params: stage.endless!, seed: 5)
        #expect(wave.spawns.allSatisfy { event.composition[$0.enemyId] != nil })
        let p = progression(clearChapters(1))
        let modifiers = p.modifiers(for: stage)
        #expect(modifiers.enemySpeedMultiplier == event.enemySpeed)
        #expect(modifiers.goldMultiplier == event.gold)
        let battle = Battle(data: gameData, stage: stage, modifiers: modifiers, seed: 5)
        #expect(battle.totalWaves == nil)
    }

    @Test func blessingWeekOffersMoreChoices() throws {
        let week = gameData.events.events.firstIndex { $0.blessingChoices == 5 }!
        let stage = try #require(StageGenerator(data: gameData).event(week: week, seed: 9))
        let battle = Battle(data: gameData, stage: stage,
                            modifiers: progression(clearChapters(1)).modifiers(for: stage), seed: 9)
        battle.offerBlessingsIfDue(gameData.features.blessing.firstWave)
        #expect(battle.blessingOffer.count == 5)
    }

    @Test func eventMilestonesPayOncePerWeek() throws {
        var p = progression(clearChapters(1))
        var stats = BattleStats()
        stats.wavesCleared = 21
        let first = p.recordEvent(week: 3, stats: stats)
        let milestones = try #require(gameData.events.event(week: 3)).milestones
        let expected = milestones.filter { $0.wave <= 21 }.reduce(0) { $0 + $1.gems } + Int(21 * gameData.events.gemsPerWave)
        #expect(first.gems == expected)
        #expect(first.eventMilestones == [10, 20])
        let again = p.recordEvent(week: 3, stats: stats)
        #expect(again.eventMilestones.isEmpty)
        // 다음 주에는 다시 받는다
        let next = p.recordEvent(week: 4, stats: stats)
        #expect(next.eventMilestones == [10, 20])
        #expect(p.save.eventBestWave == 21)
    }

    @Test func symbolWeightOverridesChangeOdds() {
        var plain = SlotMachine(data: gameData, seed: 3, chapter: 10)
        var boosted = SlotMachine(data: gameData, seed: 3, chapter: 10)
        boosted.weightOverrides = ["archer": 400]
        func archers(_ slot: inout SlotMachine) -> Int {
            (0..<300).reduce(0) { total, _ in total + slot.spin().reels.filter { $0 == "archer" }.count }
        }
        #expect(archers(&boosted) > archers(&plain) * 2)
    }

    // MARK: 스킨

    @Test func skinsCostGemsAndEquip() throws {
        let skin = gameData.skins[0]
        var p = progression { $0.gems = skin.price - 1 }
        #expect(throws: SkinError.notEnoughGems) { try p.buySkin(skin.id) }
        p.save.gems = skin.price + 5
        try p.buySkin(skin.id)
        #expect(p.save.gems == 5)
        #expect(p.equippedSkin(for: skin.unitId)?.id == skin.id)
        #expect(throws: SkinError.owned) { try p.buySkin(skin.id) }
        try p.equipSkin(nil, unitId: skin.unitId)
        #expect(p.equippedSkin(for: skin.unitId) == nil)
        let other = try #require(gameData.skins.first { $0.unitId == skin.unitId && $0.id != skin.id })
        #expect(throws: SkinError.notOwned) { try p.equipSkin(other.id, unitId: skin.unitId) }
        #expect(throws: SkinError.unknown) { try p.equipSkin(skin.id, unitId: "mage") }
    }

    @Test func oldSaveDecodesWithDefaults() throws {
        let json = #"{"gems": 12, "stars": {"1-1": 3}}"#.data(using: .utf8)!
        let save = try SaveData.decode(json)
        #expect(save.gems == 12)
        #expect(save.ownedSkins.isEmpty && save.achievements.isEmpty)
        #expect(save.settings.notifications)
        #expect(save.weekly.bestWave == 0)
    }

    // MARK: 새 신화

    func oneWave(_ enemy: String, count: Int, hp: Double) -> StageDefinition {
        StageDefinition(
            mode: .campaign(chapter: 1, stage: 1), chapter: 1, isBossStage: false, isChapterBoss: false,
            waves: [WaveDefinition(number: 1, spawns: Array(repeating: SpawnEntry(enemyId: enemy, hpMultiplier: hp), count: count),
                                   spawnInterval: 0.05, duration: 60, speedMultiplier: 1, goldMultiplier: 1, sealedSymbol: nil,
                                   hasBoss: false, isSpeedWave: false)],
            endless: nil, seed: 1)
    }

    @Test func stormChainsAcrossEnemies() {
        let battle = Battle(data: gameData, stage: oneWave("orc", count: 8, hp: 200), seed: 1)
        battle.debugPlace(unitId: "storm", grade: gameData.rules.maxGrade)
        var skills = 0
        var crits = 0
        for _ in 0..<(60 * 8) {
            battle.step()
            for event in battle.drainEvents() {
                if case .skill(_, let id) = event, id == "storm" { skills += 1 }
                if case .damage(_, _, let critical) = event, critical { crits += 1 }
            }
        }
        #expect(skills >= 1)
        #expect(crits >= gameData.unit("storm")!.skillTargets!)
    }

    @Test func dragoonIgnoresShields() {
        func damageDealt(_ unitId: String) -> Double {
            let battle = Battle(data: gameData, stage: oneWave("turtle", count: 1, hp: 500), seed: 1)
            battle.debugPlace(unitId: unitId, grade: gameData.rules.maxGrade)
            for _ in 0..<(60 * 4) { battle.step() }
            guard let enemy = battle.enemies.first else { return .infinity }
            return enemy.maxHp - enemy.hp
        }
        // 거북이는 방패가 hp 만큼 있어 일반 공격은 hp 를 거의 못 깎는다
        #expect(damageDealt("dragoon") > 0)
    }

    @Test func codexStatsRecordedInBattle() {
        let battle = Battle(data: gameData, stage: oneWave("goblin", count: 3, hp: 0.1), seed: 1)
        battle.debugPlace(unitId: "sword", grade: 2)
        for _ in 0..<(60 * 20) { battle.step() }
        #expect(battle.stats.killsByEnemy["goblin", default: 0] >= 1)
    }

    // MARK: 기간 한정 이벤트 (설날)

    @Test func limitedEventOverridesRotationOnItsWeeks() throws {
        let events = gameData.events
        let limited = try #require(events.events.first { $0.id == "lunarNewYear2027" })
        #expect(events.event(week: 5)?.id == limited.id)
        #expect(events.event(week: 6)?.id == limited.id)
        // 다른 주의 순환은 그대로
        let regular = events.events.filter { !$0.isLimited }
        for week in [0, 1, 4, 7, 12] {
            #expect(events.event(week: week)?.id == regular[week % regular.count].id)
        }
        // 2027-02-01(월) 이 5주차, 끝은 2027-02-15 0시
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        let feb1 = calendar.date(from: DateComponents(year: 2027, month: 2, day: 1, hour: 9))!
        #expect(EventTable.weekIndex(for: feb1, calendar: calendar) == 5)
        let end = events.endDate(of: limited, after: feb1, calendar: calendar)
        #expect(end == calendar.date(from: DateComponents(year: 2027, month: 2, day: 15)))
    }

    @Test func limitedEventGivesSkinOnceAndItCannotBeBought() throws {
        var p = progression(clearChapters(1))
        var stats = BattleStats()
        stats.wavesCleared = 22
        let first = p.recordEvent(week: 5, stats: stats)
        #expect(first.eventSkins == ["archer_hanbok"])
        #expect(p.ownsSkin("archer_hanbok"))
        try p.equipSkin("archer_hanbok", unitId: "archer")
        // 둘째 주에는 보석만 다시 받고 스킨은 또 주지 않는다
        let second = p.recordEvent(week: 6, stats: stats)
        #expect(second.eventMilestones == [10, 20])
        #expect(second.eventSkins.isEmpty)
        #expect(p.save.ownedSkins.filter { $0 == "archer_hanbok" }.count == 1)
        var other = progression { $0.gems = 9999 }
        #expect(throws: SkinError.eventOnly) { try other.buySkin("archer_hanbok") }
    }

    // MARK: 보스 러시 · 각성 (1.1.0)

    @Test func bossRushHasABossEveryWaveInOrder() throws {
        let generator = StageGenerator(data: gameData)
        #expect(!progression(clearChapters(4)).isBossRushUnlocked)
        #expect(progression(clearChapters(5)).isBossRushUnlocked)
        let stage = try #require(generator.bossRush(seed: 42))
        let params = try #require(stage.endless)
        let bosses = try #require(gameData.stages.bossRush).bosses
        for number in 1...(bosses.count + 2) {
            let wave = generator.endlessWave(number, params: params, seed: stage.seed)
            #expect(wave.hasBoss)
            #expect(wave.spawns.last?.enemyId == bosses[(number - 1) % bosses.count])
        }
        var p = progression(clearChapters(5))
        var stats = BattleStats()
        stats.wavesCleared = 6
        let reward = p.recordBossRush(stats: stats)
        #expect(reward.newBest && p.save.bossRushBest == 6)
        #expect(reward.gems == Int(6 * gameData.stages.bossRush!.gemsPerBoss))
        stats.wavesCleared = 3
        #expect(!p.recordBossRush(stats: stats).newBest)
        #expect(p.save.bossRushBest == 6)
    }

    @Test func awakeningAfterMaxLevelBoostsStats() throws {
        let max = gameData.upgrades.unit.maxLevel
        let costs = try #require(gameData.upgrades.unit.awakening).costs
        var p = progression { $0.gems = 99999; $0.unitLevels["sword"] = max - 1 }
        #expect(p.awakenCost("sword") == nil)
        #expect(throws: UpgradeError.maxLevel) { try p.awaken("sword") }
        p.save.unitLevels["sword"] = max
        let before = p.unitDamageMultiplier("sword")
        let speedBefore = p.unitSpeedMultiplier("sword")
        #expect(p.awakenCost("sword") == costs[0])
        try p.awaken("sword")
        #expect(p.awakenStage("sword") == 1)
        #expect(p.unitDamageMultiplier("sword") > before)
        #expect(p.unitSpeedMultiplier("sword") > speedBefore)
        #expect(p.save.gems == 99999 - costs[0])
        for _ in 1..<costs.count { try p.awaken("sword") }
        #expect(p.awakenCost("sword") == nil)
        #expect(p.achievementValue(.awakenings) == costs.count)
        p.save.gems = 0
        p.save.unitLevels["mage"] = max
        #expect(throws: UpgradeError.notEnoughGems) { try p.awaken("mage") }
    }

    @Test func seasonalEventsDoNotOverlapAndRewardEventSkins() throws {
        let limited = gameData.events.events.filter(\.isLimited)
        #expect(limited.count >= 5)
        let weeks = limited.flatMap { $0.weeks ?? [] }
        #expect(Set(weeks).count == weeks.count)
        for event in limited {
            let skins = event.milestones.compactMap(\.skin)
            #expect(skins.count == 1)
            for id in skins { #expect(gameData.skin(id)?.isEventOnly == true) }
            for week in event.weeks ?? [] { #expect(gameData.events.event(week: week)?.id == event.id) }
        }
    }

    @Test func skinPackGrantsAndRevokesOnlyItsSkins() throws {
        let pack = "com.slotdefense.game.skin_pack_1"
        var p = progression { $0.gems = 9999; $0.ownedSkins = ["sword_gold"] }
        let skins = p.skins(inPack: pack)
        #expect(skins.count == 3)
        #expect(throws: SkinError.inPack) { try p.buySkin(skins[0].id) }
        let first = p.setPack(pack, owned: true)
        let second = p.setPack(pack, owned: true)
        #expect(first && !second)
        for skin in skins { #expect(p.ownsSkin(skin.id)) }
        try p.equipSkin(skins[0].id, unitId: skins[0].unitId)
        p.setPack(pack, owned: false)
        #expect(p.save.ownedSkins == ["sword_gold"])
        #expect(p.equippedSkin(for: skins[0].unitId) == nil)
        #expect(p.save.gems == 9999)
    }
}
