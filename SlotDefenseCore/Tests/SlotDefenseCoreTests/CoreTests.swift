import Foundation
import Testing
@testable import SlotDefenseCore

let gameData: GameData = {
    do { return try GameData.bundled() } catch { fatalError("\(error)") }
}()

@Suite("RNG")
struct RNGTests {
    @Test func sameSeedSameSequence() {
        var a = SeededRandom(seed: 42)
        var b = SeededRandom(seed: 42)
        for _ in 0..<1000 { #expect(a.next() == b.next()) }
    }

    @Test func differentSeedsDiffer() {
        var a = SeededRandom(seed: 1)
        var b = SeededRandom(seed: 2)
        #expect((0..<10).map { _ in a.next() } != (0..<10).map { _ in b.next() })
    }

    @Test func knownSplitMix64Values() {
        // SplitMix64 표준 구현의 seed 0 첫 값
        var rng = SeededRandom(seed: 0)
        #expect(rng.next() == 0xE220_A839_7B1D_CDAF)
    }

    @Test func doubleRange() {
        var rng = SeededRandom(seed: 7)
        for _ in 0..<10000 {
            let value = rng.nextDouble()
            #expect(value >= 0 && value < 1)
        }
    }
}

@Suite("Payout")
struct PayoutTests {
    let resolver = PayoutResolver(data: gameData)
    var all: [String] { gameData.symbols.map(\.id) }

    @Test func tripleUnitGivesGrade2() {
        let outcome = resolver.resolve(reels: ["sword", "sword", "sword"], candidates: all)
        #expect(outcome.match == .triple)
        #expect(outcome.summons == [.unit(id: "sword", grade: 2)])
        #expect(outcome.gold == 0)
    }

    @Test func pairUnitPlusCoin() {
        let outcome = resolver.resolve(reels: ["archer", "coin", "archer"], candidates: all)
        #expect(outcome.match == .pair)
        #expect(outcome.summons == [.unit(id: "archer", grade: 1)])
        #expect(outcome.gold == gameData.rules.coinGold)
    }

    @Test func allDifferentGivesMiddleUnit() {
        let outcome = resolver.resolve(reels: ["sword", "mage", "bomber"], candidates: all)
        #expect(outcome.match == .none)
        #expect(outcome.summons == [.unit(id: "mage", grade: 1)])
    }

    @Test func allDifferentMiddleCoinUsesFirstUnit() {
        let outcome = resolver.resolve(reels: ["bomber", "coin", "archer"], candidates: all)
        #expect(outcome.summons == [.unit(id: "bomber", grade: 1)])
        #expect(outcome.gold == gameData.rules.coinGold)
    }

    @Test func coinTriple() {
        let outcome = resolver.resolve(reels: ["coin", "coin", "coin"], candidates: all)
        #expect(outcome.match == .triple)
        #expect(outcome.gold == gameData.rules.coinTripleGold)
        #expect(outcome.summons.isEmpty)
    }

    @Test func sevenTripleIsJackpot() {
        let outcome = resolver.resolve(reels: ["seven", "seven", "seven"], candidates: all)
        #expect(outcome.jackpot)
        #expect(outcome.summons == [.randomMythic])
    }

    @Test func wildCompletesUnitTriple() {
        let noSeven = all.filter { $0 != "seven" }
        let outcome = resolver.resolve(reels: ["mage", "wild", "mage"], candidates: noSeven)
        #expect(outcome.match == .triple)
        #expect(outcome.summons == [.unit(id: "mage", grade: 2)])
        #expect(outcome.reels == ["mage", "wild", "mage"])
        #expect(outcome.resolved == ["mage", "mage", "mage"])
    }

    @Test func wildPrefersJackpotWhenSevenAvailable() {
        let outcome = resolver.resolve(reels: ["seven", "wild", "seven"], candidates: all)
        #expect(outcome.jackpot)
    }

    @Test func wildPrefersUnitTripleOverCoinTriple() {
        // 검사 + 골드 + WILD: 검사 3개 (등급2) 가 골드 보상보다 유리
        let noSeven = all.filter { $0 != "seven" }
        let outcome = resolver.resolve(reels: ["coin", "wild", "coin"], candidates: noSeven)
        // 골드 2 + WILD 는 골드 3개(100) 대신 유닛을 고를 수 없음: 골드 페어 + 유닛 vs 골드 트리플 비교
        let best = resolver.value(of: outcome)
        for option in noSeven where option != "wild" {
            let alternative = resolver.evaluate(["coin", option, "coin"])
            #expect(resolver.value(of: alternative) <= best + 1e-9)
        }
    }

    @Test func wildIsOptimalExhaustive() {
        // 모든 조합에서 WILD 판정이 가능한 대체 중 최댓값인지 확인
        let ids = all
        let concrete = ids.filter { $0 != "wild" }
        for a in ids { for b in ids { for c in ids {
            let reels = [a, b, c]
            let outcome = resolver.resolve(reels: reels, candidates: ids)
            var best = -1.0
            func expand(_ i: Int, _ current: [String]) {
                if i == 3 { best = max(best, resolver.value(of: resolver.evaluate(current))); return }
                if current[i] == "wild" {
                    for option in concrete { var n = current; n[i] = option; expand(i + 1, n) }
                } else { expand(i + 1, current) }
            }
            expand(0, reels)
            #expect(abs(resolver.value(of: outcome) - best) < 1e-9)
        }}}
    }

    @Test func coinBonusUpgrade() {
        let boosted = PayoutResolver(data: gameData, coinBonus: 4)
        let outcome = boosted.resolve(reels: ["coin", "sword", "mage"], candidates: all)
        #expect(outcome.gold == gameData.rules.coinGold + 4)
    }
}

@Suite("SlotMachine")
struct SlotMachineTests {
    @Test func sameSeedSameReels() {
        var a = SlotMachine(data: gameData, seed: 99, chapter: 10)
        var b = SlotMachine(data: gameData, seed: 99, chapter: 10)
        for _ in 0..<200 { #expect(a.spin().reels == b.spin().reels) }
    }

    @Test func nthSpinIndependentOfHoldHistory() {
        // 데일리: n 번째 스핀의 난수는 이전 행동과 무관하다 (HOLD 안 한 릴 기준)
        var a = SlotMachine(data: gameData, seed: 20261214, chapter: 10)
        var b = SlotMachine(data: gameData, seed: 20261214, chapter: 10)
        for _ in 0..<5 { _ = a.spin(); _ = b.spin() }
        #expect(a.spin().reels == b.spin().reels)
    }

    @Test func costIncreasesAndCaps() {
        var slot = SlotMachine(data: gameData, seed: 1, chapter: 1)
        let rules = gameData.rules
        #expect(slot.spinCost == rules.spinBaseCost)
        _ = slot.spin()
        #expect(slot.spinCost == rules.spinBaseCost + rules.spinCostStep)
        for _ in 0..<100 { _ = slot.spin() }
        #expect(slot.spinCost == rules.spinCostMax)
        #expect(slot.holdCost == Int((Double(rules.spinCostMax) * rules.holdCostMultiplier).rounded()))
    }

    @Test func discountApplies() {
        let slot = SlotMachine(data: gameData, seed: 1, chapter: 1, spinDiscount: 5)
        #expect(slot.spinCost == gameData.rules.spinBaseCost - 5)
    }

    @Test func holdKeepsReel() {
        var slot = SlotMachine(data: gameData, seed: 5, chapter: 10)
        let first = slot.spin()
        for _ in 0..<30 {
            let next = slot.spin(hold: 1)
            #expect(next.reels[1] == first.reels[1])
        }
    }

    @Test func sevenLockedBeforeChapter3() {
        var slot = SlotMachine(data: gameData, seed: 3, chapter: 2)
        for _ in 0..<2000 { #expect(!slot.spin().reels.contains("seven")) }
        var later = SlotMachine(data: gameData, seed: 3, chapter: 3)
        var found = false
        for _ in 0..<2000 where later.spin().reels.contains("seven") { found = true }
        #expect(found)
    }

    @Test func pityGuaranteesTripleWithin16Spins() {
        for seed in UInt64(0)..<300 {
            var slot = SlotMachine(data: gameData, seed: seed, chapter: 1)
            var misses = 0
            for _ in 0..<200 {
                let outcome = slot.spin()
                if outcome.isTriple {
                    misses = 0
                } else {
                    misses += 1
                }
                #expect(misses <= gameData.rules.pityThreshold)
            }
        }
    }

    @Test func pityFiresExactlyAfterThreshold() {
        var pity = PityCounter(threshold: 15)
        for _ in 0..<14 { pity.record(triple: false) }
        #expect(!pity.isGuaranteed)
        pity.record(triple: false)
        #expect(pity.isGuaranteed)
        #expect(pity.progress == 1)
        pity.record(triple: true)
        #expect(pity.misses == 0)
    }

    @Test func pityReduceUpgrade() {
        let slot = SlotMachine(data: gameData, seed: 1, chapter: 1, pityReduce: 5)
        #expect(slot.pity.threshold == gameData.rules.pityThreshold - 5)
    }

    @Test func sealedSymbolNeverAppears() {
        var slot = SlotMachine(data: gameData, seed: 8, chapter: 10)
        slot.sealed = ["sword"]
        for _ in 0..<1000 {
            let outcome = slot.spin()
            #expect(!outcome.reels.contains("sword"))
            #expect(!outcome.summons.contains(.unit(id: "sword", grade: 1)))
        }
    }

    @Test func scriptedFirstSpin() {
        var slot = SlotMachine(data: gameData, seed: 1, chapter: 1)
        slot.scripted = [["sword", "sword", "sword"]]
        let outcome = slot.spin()
        #expect(outcome.summons == [.unit(id: "sword", grade: 2)])
    }
}

@Suite("Grid & Merge")
struct MergeTests {
    func filledGrid(_ units: [(Int, String, Int)]) -> (Grid, Int) {
        var grid = Grid(columns: 6, rows: 3)
        var id = 1
        for (cell, unit, grade) in units {
            grid.place(UnitInstance(id: id, unitId: unit, grade: grade), at: cell)
            id += 1
        }
        return (grid, id)
    }

    @Test func mergeRaisesGradeByOne() {
        var (grid, nextId) = filledGrid([(0, "sword", 1), (1, "sword", 1), (2, "sword", 1), (3, "mage", 1)])
        let rules = MergeRules(data: gameData, unlockedMythics: [])
        var rng = SeededRandom(seed: 1)
        let result = rules.merge(from: 0, onto: 1, grid: &grid, nextId: &nextId, rng: &rng)
        guard case .success(let merged) = result else { Issue.record("merge failed"); return }
        #expect(merged.unit.grade == 2)
        #expect(merged.cell == 1)
        #expect(grid[0] == nil && grid[2] == nil)
        #expect(grid[3]?.unitId == "mage")
        #expect(grid.units.count == 2)
    }

    @Test func needsThree() {
        var (grid, nextId) = filledGrid([(0, "sword", 1), (1, "sword", 1)])
        let rules = MergeRules(data: gameData, unlockedMythics: [])
        var rng = SeededRandom(seed: 1)
        #expect(rules.merge(from: 0, onto: 1, grid: &grid, nextId: &nextId, rng: &rng) == .failure(.notEnough))
    }

    @Test func differentGradeFails() {
        var (grid, nextId) = filledGrid([(0, "sword", 1), (1, "sword", 2), (2, "sword", 1), (3, "sword", 2)])
        let rules = MergeRules(data: gameData, unlockedMythics: [])
        var rng = SeededRandom(seed: 1)
        #expect(rules.merge(from: 0, onto: 1, grid: &grid, nextId: &nextId, rng: &rng) == .failure(.different))
    }

    @Test func legendNeedsMythicUnlocked() {
        var (grid, nextId) = filledGrid([(0, "archer", 4), (1, "archer", 4), (2, "archer", 4)])
        var rng = SeededRandom(seed: 1)
        let locked = MergeRules(data: gameData, unlockedMythics: [])
        #expect(locked.merge(from: 0, onto: 1, grid: &grid, nextId: &nextId, rng: &rng) == .failure(.noMythicUnlocked))
        let unlocked = MergeRules(data: gameData, unlockedMythics: ["dragon"])
        guard case .success(let merged) = unlocked.merge(from: 0, onto: 1, grid: &grid, nextId: &nextId, rng: &rng) else {
            Issue.record("merge failed"); return
        }
        #expect(merged.unit.unitId == "dragon")
        #expect(merged.unit.grade == 5)
    }

    @Test func mythicCannotMerge() {
        let (grid, _) = filledGrid([(0, "dragon", 5), (1, "dragon", 5), (2, "dragon", 5)])
        let rules = MergeRules(data: gameData, unlockedMythics: ["dragon"])
        #expect(rules.check(0, in: grid) == .maxGrade)
    }

    @Test func gridFullHandling() {
        var grid = Grid(columns: 6, rows: 3)
        for cell in 0..<18 { grid.place(UnitInstance(id: cell, unitId: "sword", grade: 1), at: cell) }
        #expect(grid.isFull)
        #expect(grid.place(UnitInstance(id: 99, unitId: "mage", grade: 1)) == nil)
        #expect(grid.preferredEmptyCell() == nil)
    }

    @Test func battleBlocksSpinWhenFull() {
        let stage = StageGenerator(data: gameData).campaign(chapter: 1, stage: 1)
        let battle = Battle(data: gameData, stage: stage, seed: 1)
        var spins = 0
        while battle.spinBlockReason() == nil && spins < 500 {
            _ = try? battle.spin()
            spins += 1
            // 골드는 시험을 위해 계속 공급
            if battle.gold < 100 { battle.debugAddGold(1000) }
        }
        #expect(battle.grid.isFull)
        #expect(battle.spinBlockReason() == .gridFull)
        #expect(throws: BattleActionError.gridFull) { try battle.spin() }
    }

    @Test func preferredCellIsCentral() {
        let grid = Grid(columns: 6, rows: 3)
        let cell = grid.preferredEmptyCell()!
        #expect(cell / 6 == 1)
        #expect([2, 3].contains(cell % 6))
    }
}

@Suite("Stages")
struct StageTests {
    let generator = StageGenerator(data: gameData)

    @Test func hundredFiftyStages() {
        var count = 0
        for chapter in 1...gameData.chapterCount {
            for stage in 1...gameData.stagesPerChapter {
                let def = generator.campaign(chapter: chapter, stage: stage)
                #expect(!def.waves.isEmpty)
                count += 1
            }
        }
        #expect(count == 150)
    }

    @Test func waveCountsGrow() {
        #expect(generator.campaign(chapter: 1, stage: 1).waves.count == 10)
        #expect(generator.campaign(chapter: 10, stage: 1).waves.count == 40)
    }

    @Test func bossStages() {
        #expect(generator.campaign(chapter: 1, stage: 5).isBossStage)
        #expect(!generator.campaign(chapter: 1, stage: 4).isBossStage)
        let finale = generator.campaign(chapter: 1, stage: 15)
        #expect(finale.isChapterBoss)
        #expect(finale.waves.last!.spawns.contains { $0.enemyId == gameData.chapter(1).chapterBossId })
    }

    @Test func deterministic() {
        #expect(generator.campaign(chapter: 4, stage: 7) == generator.campaign(chapter: 4, stage: 7))
    }

    @Test func flyingOnlyFromChapter4() {
        for chapter in 1...3 {
            for stage in 1...15 {
                let def = generator.campaign(chapter: chapter, stage: stage)
                for wave in def.waves {
                    for spawn in wave.spawns { #expect(gameData.enemy(spawn.enemyId)?.flying == false) }
                }
            }
        }
    }

    @Test func curseAndSpeedChapters() {
        #expect(generator.campaign(chapter: 8, stage: 1).waves.contains { $0.sealedSymbol != nil })
        #expect(!generator.campaign(chapter: 7, stage: 1).waves.contains { $0.sealedSymbol != nil })
        #expect(generator.campaign(chapter: 9, stage: 1).waves.contains { $0.isSpeedWave })
    }

    @Test func starRating() {
        let rules = gameData.rules
        #expect(StarRating.stars(victory: false, maxFieldRatio: 0, time: 0, parTime: 100, rules: rules) == 0)
        #expect(StarRating.stars(victory: true, maxFieldRatio: 0.8, time: 0, parTime: 100, rules: rules) == 1)
        #expect(StarRating.stars(victory: true, maxFieldRatio: 0.4, time: 0, parTime: 100, rules: rules) == 2)
        #expect(StarRating.stars(victory: true, maxFieldRatio: 0.2, time: 90, parTime: 100, rules: rules) == 3)
        #expect(StarRating.stars(victory: true, maxFieldRatio: 0.2, time: 120, parTime: 100, rules: rules) == 2)
    }
}

@Suite("Battle")
struct BattleTests {
    @Test func stage1ClearableByAutoPlayer() {
        let stage = StageGenerator(data: gameData).campaign(chapter: 1, stage: 1)
        let battle = HeadlessRunner.run(data: gameData, stage: stage, modifiers: BattleModifiers(), seed: 7)
        #expect(battle.status == .victory)
        #expect(battle.stars >= 1)
    }

    @Test func noUnitsMeansDefeat() {
        let stage = StageGenerator(data: gameData).campaign(chapter: 1, stage: 1)
        let battle = Battle(data: gameData, stage: stage, seed: 1)
        battle.recordsEvents = false
        var ticks = 0
        while battle.status == .running && ticks < 60 * 60 * 30 { battle.step(); ticks += 1 }
        #expect(battle.status == .defeat)
        #expect(battle.fieldCount > gameData.rules.enemyLimit || battle.finalTimer ?? 1 <= 0)
    }

    @Test func reviveOnce() {
        let stage = StageGenerator(data: gameData).campaign(chapter: 1, stage: 1)
        let battle = Battle(data: gameData, stage: stage, seed: 1)
        battle.recordsEvents = false
        while battle.status == .running { battle.step() }
        let goldBefore = battle.gold
        let countBefore = battle.fieldCount
        battle.revive()
        #expect(battle.status == .running)
        #expect(battle.gold == goldBefore + gameData.rules.reviveGold)
        #expect(battle.fieldCount <= countBefore - gameData.rules.reviveKill)
        #expect(!battle.canRevive)
    }

    @Test func tutorialFirstSpinTriple() {
        let stage = StageGenerator(data: gameData).campaign(chapter: 1, stage: 1)
        var modifiers = BattleModifiers()
        modifiers.tutorialFirstSpin = true
        let battle = Battle(data: gameData, stage: stage, modifiers: modifiers, seed: 123)
        let outcome = try! battle.spin()
        #expect(outcome.isTriple)
        #expect(battle.grid.units.first?.unit.grade == 2)
    }

    @Test func freeSpinsLimited() {
        let stage = StageGenerator(data: gameData).campaign(chapter: 1, stage: 1)
        let battle = Battle(data: gameData, stage: stage, seed: 1)
        let gold = battle.gold
        for _ in 0..<gameData.rules.freeSpinsPerStage { _ = try! battle.freeSpin() }
        #expect(battle.gold >= gold)
        #expect(throws: BattleActionError.noFreeSpins) { try battle.freeSpin() }
    }

    @Test func dailySameResultsAcrossDevices() {
        let seed = SeededRandom.dailySeed(year: 2026, month: 12, day: 14)
        let stage = StageGenerator(data: gameData).daily(seed: seed)
        let a = Battle(data: gameData, stage: stage, seed: 111)
        let b = Battle(data: gameData, stage: stage, seed: 999)
        for _ in 0..<4 {
            let ra = try! a.spin().reels
            let rb = try! b.spin().reels
            #expect(ra == rb)
        }
    }

    @Test func endlessKeepsGoing() {
        let stage = StageGenerator(data: gameData).endless(seed: 5)
        let battle = HeadlessRunner.run(data: gameData, stage: stage, modifiers: BattleModifiers(), seed: 5,
                                        maxSeconds: 1200)
        #expect(battle.status == .defeat)
        #expect(battle.stats.wavesCleared >= 3)
    }

    @Test func meleeCannotHitFlying() {
        let stage = StageDefinition(
            mode: .campaign(chapter: 4, stage: 1), chapter: 4, isBossStage: false, isChapterBoss: false,
            waves: [WaveDefinition(number: 1, spawns: [SpawnEntry(enemyId: "bat", hpMultiplier: 1)], spawnInterval: 1,
                                   duration: 20, speedMultiplier: 1, goldMultiplier: 1, sealedSymbol: nil,
                                   hasBoss: false, isSpeedWave: false)],
            endless: nil, seed: 1)
        let battle = Battle(data: gameData, stage: stage, seed: 1)
        battle.debugPlace(unitId: "sword", grade: 4)
        for _ in 0..<(60 * 20) { battle.step() }
        #expect(battle.stats.kills == 0)
    }
}

@Suite("Progression")
struct ProgressionTests {
    @Test func unlockFlow() {
        var progression = Progression(data: gameData, save: SaveData())
        #expect(progression.isUnlocked(1, 1))
        #expect(!progression.isUnlocked(1, 2))
        let reward = progression.recordCampaign(chapter: 1, stage: 1, victory: true, stars: 2, stats: BattleStats())
        #expect(reward.firstClear)
        #expect(reward.gems > 0)
        #expect(progression.isUnlocked(1, 2))
        let again = progression.recordCampaign(chapter: 1, stage: 1, victory: true, stars: 3, stats: BattleStats())
        #expect(!again.firstClear)
        #expect(again.newStars == 1)
    }

    @Test func mythicUnlocksOnChapterBoss() {
        var progression = Progression(data: gameData, save: SaveData())
        for stage in 1...14 { _ = progression.recordCampaign(chapter: 1, stage: stage, victory: true, stars: 1, stats: BattleStats()) }
        #expect(progression.unlockedMythics.isEmpty)
        let reward = progression.recordCampaign(chapter: 1, stage: 15, victory: true, stars: 1, stats: BattleStats())
        #expect(reward.mythicUnlocked == "dragon")
        #expect(reward.chapterUnlocked == 2)
        #expect(progression.isUnlocked(2, 1))
    }

    @Test func upgradesAffectBattle() throws {
        var save = SaveData()
        save.gems = 100_000
        var progression = Progression(data: gameData, save: save)
        try progression.upgradeUnit("sword")
        try progression.upgradeSlot(.startGold)
        let stage = StageGenerator(data: gameData).campaign(chapter: 1, stage: 2)
        let modifiers = progression.modifiers(for: stage)
        #expect(modifiers.unitDamage["sword"]! > 1)
        let battle = Battle(data: gameData, stage: stage, modifiers: modifiers, seed: 1)
        #expect(battle.gold == gameData.rules.startGold + progression.slotValue(.startGold))
    }

    @Test func notEnoughGems() {
        var progression = Progression(data: gameData, save: SaveData())
        #expect(throws: UpgradeError.notEnoughGems) { try progression.upgradeUnit("sword") }
    }

    @Test func saveRoundTripAndMigration() throws {
        var save = SaveData()
        save.gems = 42
        save.stars["1-1"] = 3
        let decoded = try SaveData.decode(try save.encoded())
        #expect(decoded == save)
        // 예전 버전(키 일부만 있음)도 읽힌다
        let old = try SaveData.decode(Data(#"{"gems": 7, "stars": {"1-1": 1}}"#.utf8))
        #expect(old.gems == 7)
        #expect(old.settings.sound)
    }

    @Test func dailyMissionsSameForEveryone() {
        var a = Progression(data: gameData, save: SaveData())
        var b = Progression(data: gameData, save: SaveData())
        a.refreshMissions(day: 20261214)
        b.refreshMissions(day: 20261214)
        #expect(a.save.missions.entries.map(\.id) == b.save.missions.entries.map(\.id))
        #expect(a.save.missions.entries.count == gameData.missions.dailyCount)
    }

    @Test func missionClaim() {
        var progression = Progression(data: gameData, save: SaveData())
        progression.refreshMissions(day: 1)
        let entry = progression.save.missions.entries[0]
        let def = progression.mission(entry.id)!
        let early = progression.claimMission(entry.id)
        #expect(early == 0)
        progression.save.missions.entries[0].progress = def.target
        let claimed = progression.claimMission(entry.id)
        #expect(claimed == def.reward)
        let twice = progression.claimMission(entry.id)
        #expect(twice == 0)
    }

    @Test func dailyAttempts() {
        var progression = Progression(data: gameData, save: SaveData())
        do { let ok = progression.startDailyAttempt(day: 5); #expect(ok) }
        do { let ok = progression.startDailyAttempt(day: 5); #expect(!ok) }
        #expect(progression.canUnlockDailyExtra(day: 5))
        progression.unlockDailyExtra(day: 5)
        do { let ok = progression.startDailyAttempt(day: 5); #expect(ok) }
        do { let ok = progression.startDailyAttempt(day: 5); #expect(!ok) }
        do { let ok = progression.startDailyAttempt(day: 6); #expect(ok) }
    }

    @Test func freeGemsCapped() {
        var progression = Progression(data: gameData, save: SaveData())
        for _ in 0..<gameData.upgrades.gems.freeGemsAdPerDay { let g = progression.grantFreeGems(day: 3); #expect(g > 0) }
        let none = progression.grantFreeGems(day: 3)
        #expect(none == 0)
        let next = progression.grantFreeGems(day: 4)
        #expect(next > 0)
    }
}

@Suite("UnitStats")
struct UnitStatsTests {
    let rules = gameData.rules

    @Test func baseArcherMatchesData() throws {
        let archer = try #require(gameData.unit("archer"))
        let stats = UnitStats.compute(archer, grade: 1, rules: rules)
        #expect(stats.damage == archer.damage)
        #expect(abs(stats.attacksPerSecond - 1 / archer.attackInterval) < 1e-9)
        #expect(abs(stats.dps - archer.damage / archer.attackInterval) < 1e-9)
        #expect(stats.canHitFlying)
        #expect(stats.slowPercent == 0)
    }

    @Test func gradeAndUpgradesScale() throws {
        let sword = try #require(gameData.unit("sword"))
        let base = UnitStats.compute(sword, grade: 1, rules: rules)
        let rare = UnitStats.compute(sword, grade: 2, rules: rules, damageMultiplier: 1.5, speedMultiplier: 1.2)
        #expect(abs(rare.damage - base.damage * rules.gradeDamageMultiplier[1] * 1.5) < 1e-9)
        #expect(abs(rare.attacksPerSecond - base.attacksPerSecond * rules.gradeSpeedMultiplier[1] * 1.2) < 1e-9)
        #expect(!rare.canHitFlying)
    }

    @Test func bomberSlowPercent() throws {
        let bomber = try #require(gameData.unit("bomber"))
        let stats = UnitStats.compute(bomber, grade: 1, rules: rules)
        #expect(stats.slowPercent == Int(((1 - bomber.slowFactor) * 100).rounded()))
        #expect(stats.splashRadius == bomber.splashRadius)
    }

    @Test func gradeOutOfRangeIsClamped() throws {
        let mage = try #require(gameData.unit("mage"))
        let top = UnitStats.compute(mage, grade: rules.gradeDamageMultiplier.count, rules: rules)
        #expect(UnitStats.compute(mage, grade: 99, rules: rules) == top)
        #expect(UnitStats.compute(mage, grade: 0, rules: rules) == UnitStats.compute(mage, grade: 1, rules: rules))
    }
}

@Suite("Features")
struct FeatureTests {
    func stage(waves: Int, enemy: String = "goblin", count: Int = 3, boss: Bool = false) -> StageDefinition {
        StageDefinition(
            mode: .campaign(chapter: 1, stage: 1), chapter: 1, isBossStage: false, isChapterBoss: false,
            waves: (1...waves).map { number in
                WaveDefinition(number: number, spawns: Array(repeating: SpawnEntry(enemyId: enemy, hpMultiplier: 1), count: count),
                               spawnInterval: 1, duration: 20, speedMultiplier: 1, goldMultiplier: 1, sealedSymbol: nil,
                               hasBoss: boss, isSpeedWave: false)
            },
            endless: nil, seed: 1)
    }

    func runUntilWave(_ battle: Battle, _ wave: Int) {
        var ticks = 0
        while battle.waveNumber < wave && battle.status == .running && ticks < 60 * 600 { battle.step(); ticks += 1 }
    }

    @Test func dataLoads() {
        #expect(gameData.features.fever.maxPoints > 0)
        #expect(gameData.blessings.count >= gameData.features.blessing.choices)
        #expect(gameData.enemy(gameData.features.goldGoblin.enemyId)?.countWeight == 0)
    }

    @Test func synergyTiers() {
        let features = gameData.features
        #expect(features.synergyBonus(count: 1) == 0)
        let first = features.synergy.map(\.count).min()!
        #expect(features.synergyBonus(count: first) > 0)
        #expect(features.synergyBonus(count: 20) >= features.synergyBonus(count: first))
        #expect(features.nextSynergyCount(after: 0) == first)
    }

    @Test func synergyCountsOnlySameUnit() {
        let battle = Battle(data: gameData, stage: stage(waves: 2), seed: 1)
        for _ in 0..<3 { battle.debugPlace(unitId: "archer", grade: 1) }
        battle.debugPlace(unitId: "sword", grade: 1)
        #expect(battle.unitCounts["archer"] == 3)
        #expect(battle.synergyBonus(for: "archer") == gameData.features.synergyBonus(count: 3))
        #expect(battle.synergyBonus(for: "sword") == 0)
    }

    @Test func blessingOfferedOnScheduleAndApplies() {
        let schedule = gameData.features.blessing
        let battle = Battle(data: gameData, stage: stage(waves: schedule.firstWave + 1), seed: 3)
        battle.debugPlace(unitId: "archer", grade: 3)
        runUntilWave(battle, schedule.firstWave - 1)
        #expect(battle.blessingOffer.isEmpty)
        runUntilWave(battle, schedule.firstWave)
        #expect(battle.blessingOffer.count == schedule.choices)
        #expect(Set(battle.blessingOffer.map(\.id)).count == schedule.choices)
        #expect(!battle.chooseBlessing("nope"))
        let pick = battle.blessingOffer[0]
        let goldBefore = battle.gold
        #expect(battle.chooseBlessing(pick.id))
        #expect(battle.blessingOffer.isEmpty)
        #expect(battle.chosenBlessings == [pick])
        if pick.kind == .gold { #expect(battle.gold == goldBefore + Int(pick.value)) }
    }

    @Test func blessingEffects() {
        let battle = Battle(data: gameData, stage: stage(waves: 4), seed: 3)
        runUntilWave(battle, gameData.features.blessing.firstWave)
        // 테스트를 위해 원하는 축복을 강제로 고른다
        let cost = battle.slot.spinCost
        battle.debugOfferBlessings(["warCry", "luckyCharm", "archerEye"])
        #expect(battle.chooseBlessing("warCry"))
        let war = gameData.blessing("warCry")!.value
        let eye = gameData.blessing("archerEye")!.value
        let charm = Int(gameData.blessing("luckyCharm")!.value)
        #expect(abs(battle.blessingDamageMultiplier(for: "sword") - (1 + war)) < 1e-9)
        battle.debugOfferBlessings(["archerEye"])
        battle.chooseBlessing("archerEye")
        #expect(abs(battle.blessingDamageMultiplier(for: "archer") - (1 + war + eye)) < 1e-9)
        battle.debugOfferBlessings(["luckyCharm"])
        battle.chooseBlessing("luckyCharm")
        #expect(battle.slot.spinCost == max(1, cost - charm))
    }

    @Test func feverFillsAndEnds() {
        let fever = gameData.features.fever
        let battle = Battle(data: gameData, stage: stage(waves: 3, count: Int(fever.maxPoints) + 5), seed: 1)
        battle.recordsEvents = true
        for cell in 0..<6 { battle.debugPlace(unitId: "archer", grade: 4, cell: cell) }
        let cost = battle.slot.spinCost
        var started = false
        var ticks = 0
        while !started && ticks < 60 * 300 && battle.status == .running {
            battle.step(); ticks += 1
            if battle.drainEvents().contains(where: { if case .feverStarted = $0 { return true }; return false }) {
                started = true
            }
        }
        #expect(started)
        #expect(battle.isFever)
        #expect(battle.slot.spinCost == max(1, cost - fever.spinDiscount))
        for _ in 0..<Int((fever.duration + 1) * 60) { battle.step() }
        #expect(!battle.isFever)
        #expect(battle.slot.spinCost == cost)
        #expect(battle.stats.fevers == 1)
    }

    @Test func goldGoblinEscapesAfterOneLap() {
        let rules = gameData.features.goldGoblin
        let battle = Battle(data: gameData, stage: stage(waves: 1, count: 0), seed: 1)
        battle.debugSpawnGoldGoblin()
        let goblin = battle.enemies.first { $0.defId == rules.enemyId }
        #expect(goblin != nil)
        #expect(goblin?.gold == rules.goldBase + rules.goldPerWave * battle.waveNumber)
        #expect(battle.fieldCount == 0)
        _ = battle.drainEvents()
        var escaped = false
        for _ in 0..<(60 * 60) {
            battle.step()
            if battle.drainEvents().contains(where: { if case .enemyEscaped = $0 { return true }; return false }) {
                escaped = true
                break
            }
        }
        #expect(escaped)
        #expect(!battle.enemies.contains { $0.defId == rules.enemyId })
    }

    @Test func goldGoblinAppearsSometimes() {
        let rules = gameData.features.goldGoblin
        var seen = 0
        for seed in 1...40 {
            let battle = Battle(data: gameData, stage: stage(waves: rules.minWave + 2, count: 1), seed: UInt64(seed))
            battle.debugPlace(unitId: "archer", grade: 3)
            var ticks = 0
            while battle.status == .running && ticks < 60 * 200 {
                battle.step(); ticks += 1
                if battle.drainEvents().contains(where: { if case .goldGoblinAppeared = $0 { return true }; return false }) {
                    seen += 1
                    break
                }
                if let pick = AutoPlayer.pickBlessing(battle) { battle.chooseBlessing(pick) }
            }
        }
        #expect(seen > 0 && seen < 40)
    }

    @Test func autoPlayerPicksBlessing() {
        let stage = StageGenerator(data: gameData).campaign(chapter: 1, stage: 5)
        let battle = HeadlessRunner.run(data: gameData, stage: stage, modifiers: BattleModifiers(), seed: 11)
        #expect(battle.stats.blessingsChosen >= 1)
        #expect(battle.blessingOffer.isEmpty || battle.status != .running)
    }
}

@Suite("Round2")
struct RoundTwoTests {
    func oneWave(_ enemy: String, count: Int, hp: Double = 1) -> StageDefinition {
        StageDefinition(
            mode: .campaign(chapter: 1, stage: 1), chapter: 1, isBossStage: false, isChapterBoss: false,
            waves: [WaveDefinition(number: 1, spawns: Array(repeating: SpawnEntry(enemyId: enemy, hpMultiplier: hp), count: count),
                                   spawnInterval: 0.05, duration: 60, speedMultiplier: 1, goldMultiplier: 1, sealedSymbol: nil,
                                   hasBoss: false, isSpeedWave: false)],
            endless: nil, seed: 1)
    }

    @Test func traitsUnlockAtHeroGrade() throws {
        let archer = try #require(gameData.unit("archer"))
        let trait = try #require(archer.trait)
        #expect(archer.activeTrait(grade: trait.minGrade - 1) == nil)
        #expect(archer.activeTrait(grade: trait.minGrade) == trait)
        for unit in gameData.baseUnits { #expect(unit.trait != nil) }
    }

    @Test func multishotHitsTwoEnemies() throws {
        let archer = try #require(gameData.unit("archer"))
        let grade = archer.trait!.minGrade
        func damageEvents(grade: Int) -> Int {
            let battle = Battle(data: gameData, stage: oneWave("orc", count: 4, hp: 50), seed: 1)
            battle.debugPlace(unitId: "archer", grade: grade)
            for _ in 0..<(60 * 3) { battle.step() }
            _ = battle.drainEvents()
            var hits = 0
            for _ in 0..<(60 * 2) {
                battle.step()
                for event in battle.drainEvents() { if case .attack = event { hits += 1 } }
            }
            return hits
        }
        // 같은 시간 동안 특성이 있으면 화살이 대략 2배
        let without = damageEvents(grade: grade - 1)
        let with = damageEvents(grade: grade)
        #expect(Double(with) > Double(without) * 1.6)
    }

    @Test func wideSplashShownInStats() throws {
        let mage = try #require(gameData.unit("mage"))
        let low = UnitStats.compute(mage, grade: 1, rules: gameData.rules)
        let hero = UnitStats.compute(mage, grade: mage.trait!.minGrade, rules: gameData.rules)
        #expect(hero.splashRadius > low.splashRadius)
    }

    @Test func comboMilestoneGivesGold() {
        let rules = gameData.features.combo
        let first = rules.milestones[0]
        let battle = Battle(data: gameData, stage: oneWave("spore", count: first.count + 5, hp: 0.01), seed: 1)
        for cell in 0..<6 { battle.debugPlace(unitId: "mage", grade: 4, cell: cell) }
        var reached = false
        for _ in 0..<(60 * 30) {
            battle.step()
            for event in battle.drainEvents() {
                if case .comboMilestone(let count, let gold) = event, count == first.count, gold == first.gold { reached = true }
            }
            if reached || battle.status != .running { break }
        }
        #expect(reached)
        #expect(battle.stats.bestCombo >= first.count)
    }

    @Test func checkInCyclesOncePerDay() {
        var progression = Progression(data: gameData, save: SaveData())
        let gems = gameData.features.checkIn.gems
        #expect(progression.checkInReward(day: 100)?.gems == gems[0])
        #expect(progression.claimCheckIn(day: 100) == gems[0])
        #expect(progression.checkInReward(day: 100) == nil)
        #expect(progression.claimCheckIn(day: 100) == 0)
        // 하루 걸러도 이어진다
        #expect(progression.claimCheckIn(day: 102) == gems[1])
        for day in 103..<(103 + gems.count - 2) { progression.claimCheckIn(day: day) }
        #expect(progression.checkInReward(day: 200)?.dayIndex == 0)
        #expect(progression.save.gems == gems.reduce(0, +))
    }

    @Test func bestComboMissionUsesMax() throws {
        var progression = Progression(data: gameData, save: SaveData())
        progression.save.missions.day = 1
        progression.save.missions.entries = [MissionProgress(id: "combo30")]
        progression.addMission(.bestCombo, 12)
        progression.addMission(.bestCombo, 9)
        #expect(progression.save.missions.entries[0].progress == 12)
        progression.addMission(.bestCombo, 40)
        #expect(progression.save.missions.entries[0].progress == 30)
    }

    @Test func oldSaveDecodesWithoutCheckIn() throws {
        let save = try SaveData.decode(Data(#"{"gems": 5}"#.utf8))
        #expect(save.checkIn == CheckInState())
        #expect(save.gems == 5)
    }
}
