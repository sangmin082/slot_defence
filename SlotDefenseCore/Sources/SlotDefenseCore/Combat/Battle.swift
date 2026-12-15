/// 필드 위의 적 하나
public struct EnemyInstance: Identifiable, Sendable {
    public var id: Int
    public var defId: String
    public var hp: Double
    public var maxHp: Double
    public var shield: Double
    public var maxShield: Double
    public var baseSpeed: Double
    /// 경로를 따라 지금까지 이동한 거리 (가장 큰 적이 '가장 앞선 적')
    public var distance: Double
    public var slowFactor: Double = 1
    public var slowTimer: Double = 0
    public var frozenTimer: Double = 0
    public var flying: Bool
    public var countWeight: Int
    public var gold: Int
    public var regenPerSecond: Double
    public var boss: Bool
    public var elite: Bool
    public var splitInto: String?
    public var splitCount: Int
    public var hpMultiplier: Double
    public var scale: Double

    public var isAlive: Bool { hp > 0 }
    public var hpRatio: Double { maxHp > 0 ? max(0, hp / maxHp) : 0 }
    public var isSlowed: Bool { slowTimer > 0 }
    public var isFrozen: Bool { frozenTimer > 0 }
}

/// 메타 성장(강화·해금)이 전투에 주는 효과
public struct BattleModifiers: Sendable, Equatable {
    public var unitDamage: [String: Double] = [:]
    public var unitSpeed: [String: Double] = [:]
    public var startGoldBonus: Int = 0
    public var spinDiscount: Int = 0
    public var pityReduce: Int = 0
    public var coinBonus: Int = 0
    public var unlockedMythics: [String] = []
    public var holdUnlocked: Bool = true
    /// 첫 스핀 3개 일치 확정 (튜토리얼)
    public var tutorialFirstSpin: Bool = false
    /// 광고 없이 쓰는 무료 스핀 (광고 제거 구매자)
    public var bonusFreeSpins: Int = 0

    public init() {}
}

public enum BattleStatus: String, Sendable {
    case running, victory, defeat
}

public enum BattleEvent: Sendable {
    case waveStarted(number: Int, boss: Bool, sealedSymbol: String?, speedUp: Bool)
    case enemySpawned(id: Int)
    case enemyKilled(id: Int, position: Point, gold: Int, boss: Bool)
    case attack(unitInstanceId: Int, unitId: String, from: Point, to: Point, splash: Double)
    case damage(position: Point, amount: Double, critical: Bool)
    case skill(cell: Int, unitId: String)
    case summoned(cell: Int, unit: UnitInstance)
    case merged(MergeResult)
    case sold(cell: Int, gold: Int)
    case spun(SlotOutcome)
    case refunded(gold: Int)
    case revived
    case victory
    case defeat
}

public struct BattleStats: Sendable, Equatable {
    public var kills = 0
    public var bossKills = 0
    public var spins = 0
    public var holdSpins = 0
    public var freeSpins = 0
    public var triples = 0
    public var jackpots = 0
    public var merges = 0
    public var mythicSummons = 0
    public var goldEarned = 0
    public var maxFieldRatio = 0.0
    public var wavesCleared = 0
    public var highestGrade = 1
}

public enum BattleActionError: Error, Equatable, Sendable {
    case notEnoughGold
    case gridFull
    case holdLocked
    case noFreeSpins
    case notRunning
    case invalidCell
}

/// 전투 한 판의 전체 상태와 규칙. 고정 타임스텝(1/60초)으로 진행한다.
/// UI 는 이 객체를 읽어 그리기만 하고, 조작은 공개 메서드로만 한다.
public final class Battle {
    public static let tick = 1.0 / 60.0

    public let data: GameData
    public let stage: StageDefinition
    public let modifiers: BattleModifiers
    public let path: LoopPath
    public let generator: StageGenerator
    public var mergeRules: MergeRules

    public private(set) var grid: Grid
    public private(set) var slot: SlotMachine
    public private(set) var gold: Int
    public private(set) var enemies: [EnemyInstance] = []
    public private(set) var time: Double = 0
    public private(set) var status: BattleStatus = .running
    public private(set) var waveNumber = 0
    public private(set) var currentWave: WaveDefinition?
    public private(set) var stats = BattleStats()
    public private(set) var freeSpinsUsed = 0
    public private(set) var revived = false
    /// 마지막 웨이브가 다 나온 뒤 남은 처치 시간
    public private(set) var finalTimer: Double?
    public private(set) var waveTimer: Double = 0

    /// UI 이벤트를 모을지 (시뮬레이터는 끔)
    public var recordsEvents = true
    private var events: [BattleEvent] = []
    private var spawnQueue: [SpawnEntry] = []
    private var spawnTimer: Double = 0
    private var waveElapsed: Double = 0
    private var accumulator: Double = 0
    private var nextUnitId = 1
    private var nextEnemyId = 1
    private var rng: SeededRandom
    private var mergeRng: SeededRandom
    private var unitPositions: [Point]
    private var enemyPositions: [Point] = []

    public init(data: GameData, stage: StageDefinition, modifiers: BattleModifiers = BattleModifiers(), seed: UInt64) {
        self.data = data
        self.stage = stage
        self.modifiers = modifiers
        path = LoopPath(rules: data.rules)
        generator = StageGenerator(data: data)
        mergeRules = MergeRules(data: data, unlockedMythics: modifiers.unlockedMythics)
        grid = Grid(columns: data.rules.gridColumns, rows: data.rules.gridRows)
        unitPositions = (0..<grid.count).map { Grid.cellCenter($0, rules: data.rules) }
        // 데일리는 날짜 시드로 슬롯·전투가 모두 고정된다
        let battleSeed: UInt64
        if case .daily(let daySeed) = stage.mode { battleSeed = daySeed } else { battleSeed = seed }
        rng = SeededRandom.derived(seed: battleSeed, stream: 2, index: 0)
        mergeRng = SeededRandom.derived(seed: battleSeed, stream: 3, index: 0)
        let symbolChapter = stage.isEndless ? data.chapterCount : stage.chapter
        slot = SlotMachine(data: data, seed: battleSeed, chapter: symbolChapter, coinBonus: modifiers.coinBonus,
                           spinDiscount: modifiers.spinDiscount, pityReduce: modifiers.pityReduce,
                           holdUnlocked: modifiers.holdUnlocked)
        if modifiers.tutorialFirstSpin,
           let symbol = data.symbols.first(where: { $0.unitId == data.rules.tutorialFirstSpinUnit }) {
            slot.scripted = [[symbol.id, symbol.id, symbol.id]]
        }
        gold = data.rules.startGold + modifiers.startGoldBonus
        startWave(1)
    }

    // MARK: - 읽기 전용 정보

    public var rules: GameRules { data.rules }
    public var fieldCount: Int { enemies.reduce(0) { $0 + ($1.isAlive ? $1.countWeight : 0) } }
    public var fieldRatio: Double { Double(fieldCount) / Double(rules.enemyLimit) }
    public var totalWaves: Int? { stage.totalWaves }
    public var freeSpinsLeft: Int { max(0, rules.freeSpinsPerStage + modifiers.bonusFreeSpins - freeSpinsUsed) }
    public var canRevive: Bool { status == .defeat && !revived }
    public var unitPositionsByCell: [Point] { unitPositions }

    public func enemyPosition(_ enemy: EnemyInstance) -> Point { path.position(at: enemy.distance) }

    public func spinBlockReason(hold: Bool = false) -> BattleActionError? {
        if status != .running { return .notRunning }
        if grid.isFull { return .gridFull }
        if hold && !slot.holdUnlocked { return .holdLocked }
        if gold < (hold ? slot.holdCost : slot.spinCost) { return .notEnoughGold }
        return nil
    }

    public func drainEvents() -> [BattleEvent] {
        defer { events.removeAll(keepingCapacity: true) }
        return events
    }

    private func emit(_ event: @autoclosure () -> BattleEvent) {
        if recordsEvents { events.append(event()) }
    }

    // MARK: - 조작

    @discardableResult
    public func spin(hold: Int? = nil) throws -> SlotOutcome {
        if let reason = spinBlockReason(hold: hold != nil) { throw reason }
        if let hold, !(0..<3).contains(hold) { throw BattleActionError.invalidCell }
        gold -= hold == nil ? slot.spinCost : slot.holdCost
        if hold != nil { stats.holdSpins += 1 }
        return performSpin(hold: hold)
    }

    /// 광고 보상(또는 광고 제거 구매자 혜택) 무료 스핀
    @discardableResult
    public func freeSpin() throws -> SlotOutcome {
        if status != .running { throw BattleActionError.notRunning }
        if grid.isFull { throw BattleActionError.gridFull }
        if freeSpinsLeft <= 0 { throw BattleActionError.noFreeSpins }
        freeSpinsUsed += 1
        stats.freeSpins += 1
        return performSpin(hold: nil)
    }

    private func performSpin(hold: Int?) -> SlotOutcome {
        let outcome = slot.spin(hold: hold)
        stats.spins += 1
        if outcome.isTriple { stats.triples += 1 }
        if outcome.jackpot { stats.jackpots += 1 }
        emit(.spun(outcome))
        addGold(outcome.gold)
        for summon in outcome.summons {
            let (unitId, grade) = resolve(summon)
            if data.unit(unitId)?.mythic == true { stats.mythicSummons += 1 }
            let unit = UnitInstance(id: nextUnitId, unitId: unitId, grade: grade)
            if let cell = grid.place(unit) {
                nextUnitId += 1
                stats.highestGrade = max(stats.highestGrade, grade)
                emit(.summoned(cell: cell, unit: unit))
            } else {
                // 자리가 없으면 판매가로 돌려준다
                let refund = rules.sellRefund[min(grade, rules.sellRefund.count) - 1]
                addGold(refund)
                emit(.refunded(gold: refund))
            }
        }
        return outcome
    }

    private func resolve(_ summon: Summon) -> (String, Int) {
        switch summon {
        case .unit(let id, let grade):
            return (id, grade)
        case .randomBase(let grade):
            let base = data.baseUnits
            return (base[rng.nextInt(base.count)].id, min(grade, rules.maxGrade - 1))
        case .randomMythic:
            let mythics = modifiers.unlockedMythics
            if mythics.isEmpty {
                let base = data.baseUnits
                return (base[rng.nextInt(base.count)].id, rules.maxGrade - 1)
            }
            return (mythics[rng.nextInt(mythics.count)], rules.maxGrade)
        }
    }

    /// `from` 칸 유닛을 `onto` 칸 위에 놓는다: 같은 유닛이면 3합성, 아니면 자리 바꾸기
    @discardableResult
    public func drop(from: Int, onto: Int) -> Result<MergeResult?, MergeError> {
        guard status == .running, grid[from] != nil, from != onto else { return .success(nil) }
        if let a = grid[from], let b = grid[onto], a.unitId == b.unitId, a.grade == b.grade {
            return merge(from: from, onto: onto).map { Optional($0) }
        }
        grid.swap(from, onto)
        return .success(nil)
    }

    @discardableResult
    public func merge(from: Int, onto: Int) -> Result<MergeResult, MergeError> {
        let result = mergeRules.merge(from: from, onto: onto, grid: &grid, nextId: &nextUnitId, rng: &mergeRng)
        if case .success(let merged) = result {
            stats.merges += 1
            stats.highestGrade = max(stats.highestGrade, merged.unit.grade)
            if data.unit(merged.unit.unitId)?.mythic == true { stats.mythicSummons += 1 }
            emit(.merged(merged))
        }
        return result
    }

    /// 판매: 등급별 골드 환급
    @discardableResult
    public func sell(cell: Int) -> Int? {
        guard status == .running, let unit = grid.remove(at: cell) else { return nil }
        let refund = rules.sellRefund[min(unit.grade, rules.sellRefund.count) - 1]
        gold += refund
        emit(.sold(cell: cell, gold: refund))
        return refund
    }

    public func sellValue(cell: Int) -> Int? {
        guard let unit = grid[cell] else { return nil }
        return rules.sellRefund[min(unit.grade, rules.sellRefund.count) - 1]
    }

    /// 부활: 앞선 적부터 제거하고 골드 지급. 스테이지당 1회.
    public func revive() {
        guard canRevive else { return }
        revived = true
        var removed = 0
        let order = enemies.indices.sorted { a, b in
            if enemies[a].boss != enemies[b].boss { return !enemies[a].boss }
            return enemies[a].distance > enemies[b].distance
        }
        var dead = Set<Int>()
        for index in order where removed < rules.reviveKill {
            removed += enemies[index].countWeight
            dead.insert(enemies[index].id)
        }
        enemies.removeAll { dead.contains($0.id) }
        gold += rules.reviveGold
        if let timer = finalTimer, timer <= 0 { finalTimer = 30 }
        status = .running
        emit(.revived)
    }

    /// 화면 갱신 간격만큼 진행한다 (내부는 고정 타임스텝)
    public func advance(by seconds: Double) {
        accumulator += min(seconds, 0.25)
        while accumulator >= Self.tick {
            accumulator -= Self.tick
            step()
        }
    }

    // MARK: - 한 틱

    public func step() {
        guard status == .running else { return }
        let dt = Self.tick
        time += dt
        waveElapsed += dt
        updateSpawns(dt)
        moveEnemies(dt)
        enemyPositions = enemies.map { path.position(at: $0.distance) }
        unitsAct(dt)
        removeDead()
        updateWave(dt)
        let ratio = fieldRatio
        stats.maxFieldRatio = max(stats.maxFieldRatio, ratio)
        if status == .running && fieldCount > rules.enemyLimit {
            lose()
        }
    }

    private func startWave(_ number: Int) {
        let wave: WaveDefinition
        if let params = stage.endless {
            wave = generator.endlessWave(number, params: params, seed: stage.seed)
        } else {
            wave = stage.waves[number - 1]
        }
        waveNumber = number
        currentWave = wave
        spawnQueue = wave.spawns
        spawnTimer = 0
        waveTimer = wave.duration
        waveElapsed = 0
        slot.sealed = wave.sealedSymbol.map { [$0] } ?? []
        emit(.waveStarted(number: number, boss: wave.hasBoss, sealedSymbol: wave.sealedSymbol, speedUp: wave.isSpeedWave))
    }

    private var isLastWave: Bool {
        guard let total = stage.totalWaves else { return false }
        return waveNumber >= total
    }

    private func updateSpawns(_ dt: Double) {
        guard !spawnQueue.isEmpty else { return }
        spawnTimer -= dt
        while spawnTimer <= 0, !spawnQueue.isEmpty {
            spawn(spawnQueue.removeFirst(), at: 0)
            spawnTimer += currentWave?.spawnInterval ?? 1
        }
    }

    private func spawn(_ entry: SpawnEntry, at distance: Double) {
        guard let def = data.enemy(entry.enemyId) else { return }
        let hp = def.hp * entry.hpMultiplier
        let enemy = EnemyInstance(
            id: nextEnemyId, defId: def.id, hp: hp, maxHp: hp,
            shield: hp * def.shieldRatio, maxShield: hp * def.shieldRatio,
            baseSpeed: def.speed * (currentWave?.speedMultiplier ?? 1), distance: distance,
            flying: def.flying, countWeight: def.countWeight,
            gold: Int((Double(def.gold) * (currentWave?.goldMultiplier ?? 1)
                * (entry.elite || def.boss ? rules.eliteGoldMultiplier : 1)).rounded()),
            regenPerSecond: def.regenPerSecond, boss: def.boss, elite: entry.elite,
            splitInto: def.splitInto, splitCount: def.splitCount, hpMultiplier: entry.hpMultiplier, scale: def.scale)
        nextEnemyId += 1
        enemies.append(enemy)
        emit(.enemySpawned(id: enemy.id))
    }

    private func moveEnemies(_ dt: Double) {
        for index in enemies.indices {
            if enemies[index].frozenTimer > 0 {
                enemies[index].frozenTimer -= dt
                continue
            }
            var speed = enemies[index].baseSpeed
            if enemies[index].slowTimer > 0 {
                enemies[index].slowTimer -= dt
                speed *= enemies[index].slowFactor
            } else {
                enemies[index].slowFactor = 1
            }
            enemies[index].distance += speed * dt
            if enemies[index].regenPerSecond > 0, enemies[index].hp > 0 {
                enemies[index].hp = min(enemies[index].maxHp,
                                        enemies[index].hp + enemies[index].maxHp * enemies[index].regenPerSecond * dt)
            }
        }
    }

    private func attackSpeedBuff() -> Double {
        var buff = 1.0
        for (_, unit) in grid.units {
            if let def = data.unit(unit.unitId), def.role == .mythicBuff {
                buff += def.skillPower ?? 0
            }
        }
        return min(buff, 2.0)
    }

    private func unitDamage(_ def: UnitDef, grade: Int) -> Double {
        UnitStats.damage(def, grade: grade, rules: rules, damageMultiplier: modifiers.unitDamage[def.id] ?? 1)
    }

    private func unitsAct(_ dt: Double) {
        guard !enemies.isEmpty else {
            // 적이 없어도 쿨다운은 흐른다
            for (cell, unit) in grid.units where unit.cooldown > 0 {
                var updated = unit
                updated.cooldown -= dt
                grid[cell] = updated
            }
            return
        }
        let buff = attackSpeedBuff()
        for (cell, original) in grid.units {
            guard let def = data.unit(original.unitId) else { continue }
            var unit = original
            let damage = unitDamage(def, grade: unit.grade)

            if let interval = def.skillInterval {
                unit.skillCooldown -= dt
                if unit.skillCooldown <= 0 {
                    if useSkill(def, damage: damage, cell: cell) {
                        unit.skillCooldown = interval
                    } else {
                        unit.skillCooldown = 0
                    }
                }
            }

            unit.cooldown -= dt
            if unit.cooldown <= 0 {
                if let target = findTarget(from: unitPositions[cell], def: def) {
                    attack(def, damage: damage, target: target, unit: unit, cell: cell)
                    let speed = UnitStats.speedMultiplier(grade: unit.grade, rules: rules,
                                                          speedMultiplier: modifiers.unitSpeed[def.id] ?? 1, buff: buff)
                    unit.cooldown = def.attackInterval / speed
                } else {
                    unit.cooldown = 0
                }
            }
            grid[cell] = unit
        }
    }

    /// 사거리 안에서 가장 앞선(가장 멀리 이동한) 적
    private func findTarget(from position: Point, def: UnitDef) -> Int? {
        let rangeSquared = def.range * def.range
        var best: Int?
        var bestDistance = -Double.infinity
        for index in enemies.indices where enemies[index].hp > 0 {
            if enemies[index].flying && !def.canHitFlying { continue }
            if enemies[index].distance <= bestDistance { continue }
            if enemyPositions[index].distanceSquared(to: position) <= rangeSquared {
                best = index
                bestDistance = enemies[index].distance
            }
        }
        return best
    }

    private func attack(_ def: UnitDef, damage: Double, target: Int, unit: UnitInstance, cell: Int) {
        let targetPosition = enemyPositions[target]
        emit(.attack(unitInstanceId: unit.id, unitId: def.id, from: unitPositions[cell], to: targetPosition,
                     splash: def.splashRadius))
        if def.splashRadius > 0 {
            let radiusSquared = def.splashRadius * def.splashRadius
            for index in enemies.indices where enemies[index].hp > 0 {
                guard enemyPositions[index].distanceSquared(to: targetPosition) <= radiusSquared else { continue }
                if enemies[index].flying && !def.canHitFlying { continue }
                hit(index, damage, splash: true)
                if def.slowFactor < 1 {
                    enemies[index].slowFactor = min(enemies[index].slowFactor, def.slowFactor)
                    enemies[index].slowTimer = max(enemies[index].slowTimer, def.slowDuration)
                }
            }
            emit(.damage(position: targetPosition, amount: damage, critical: unit.grade >= 4))
        } else {
            hit(target, damage, splash: false)
            if def.role == .mythicExecute, let threshold = def.skillPower,
               enemies[target].hp > 0, !enemies[target].boss,
               enemies[target].hp / enemies[target].maxHp < threshold {
                enemies[target].hp = 0
                enemies[target].shield = 0
            }
            emit(.damage(position: targetPosition, amount: damage, critical: unit.grade >= 4))
        }
    }

    private func hit(_ index: Int, _ amount: Double, splash: Bool) {
        var remaining = amount
        if enemies[index].shield > 0 {
            let multiplier = splash ? rules.shieldSplashMultiplier : 1
            let effective = remaining * multiplier
            let absorbed = min(enemies[index].shield, effective)
            enemies[index].shield -= absorbed
            remaining = (effective - absorbed) / multiplier
        }
        enemies[index].hp -= remaining
    }

    /// 신화 스킬. 쓸 대상이 없으면 false.
    private func useSkill(_ def: UnitDef, damage: Double, cell: Int) -> Bool {
        guard !enemies.isEmpty else { return false }
        switch def.role {
        case .mythicNuke:
            let power = damage * (def.skillPower ?? 1)
            for index in enemies.indices where enemies[index].hp > 0 {
                hit(index, power, splash: true)
            }
        case .mythicFreeze:
            let duration = def.skillPower ?? 1.5
            for index in enemies.indices where enemies[index].hp > 0 {
                if enemies[index].boss {
                    enemies[index].slowFactor = min(enemies[index].slowFactor, 0.5)
                    enemies[index].slowTimer = max(enemies[index].slowTimer, duration)
                } else {
                    enemies[index].frozenTimer = max(enemies[index].frozenTimer, duration)
                }
            }
        default:
            return false
        }
        emit(.skill(cell: cell, unitId: def.id))
        return true
    }

    private func removeDead() {
        guard enemies.contains(where: { $0.hp <= 0 }) else { return }
        var children: [(SpawnEntry, Double)] = []
        for enemy in enemies where enemy.hp <= 0 {
            stats.kills += 1
            if enemy.boss { stats.bossKills += 1 }
            addGold(enemy.gold)
            emit(.enemyKilled(id: enemy.id, position: path.position(at: enemy.distance), gold: enemy.gold,
                              boss: enemy.boss))
            if let child = enemy.splitInto, enemy.splitCount > 0 {
                for offset in 0..<enemy.splitCount {
                    children.append((SpawnEntry(enemyId: child, hpMultiplier: enemy.hpMultiplier),
                                     max(0, enemy.distance - Double(offset) * 8)))
                }
            }
        }
        enemies.removeAll { $0.hp <= 0 }
        for (entry, distance) in children {
            spawn(entry, at: distance)
        }
    }

    private func updateWave(_ dt: Double) {
        guard status == .running else { return }
        waveTimer -= dt
        if isLastWave {
            if spawnQueue.isEmpty {
                if finalTimer == nil { finalTimer = rules.finalWaveTimeLimit }
                finalTimer! -= dt
                if enemies.isEmpty {
                    stats.wavesCleared = waveNumber
                    addGold(waveBonus())
                    status = .victory
                    emit(.victory)
                } else if finalTimer! <= 0 {
                    lose()
                }
            }
            return
        }
        let cleared = spawnQueue.isEmpty && enemies.isEmpty && waveElapsed >= rules.earlyWaveDelay
        if waveTimer <= 0 || cleared {
            stats.wavesCleared = waveNumber
            addGold(waveBonus())
            startWave(waveNumber + 1)
        }
    }

    private func waveBonus() -> Int {
        rules.waveClearBonusBase + rules.waveClearBonusPerWave * waveNumber
    }

    private func addGold(_ amount: Int) {
        guard amount > 0 else { return }
        gold += amount
        stats.goldEarned += amount
    }

    private func lose() {
        status = .defeat
        emit(.defeat)
    }

    // MARK: - 디버그

    func setGoldForDebug(_ value: Int) { gold = max(0, value) }

    func placeForDebug(unitId: String, grade: Int, cell: Int?) -> Int? {
        let unit = UnitInstance(id: nextUnitId, unitId: unitId, grade: grade)
        guard let placed = grid.place(unit, at: cell) else { return nil }
        nextUnitId += 1
        emit(.summoned(cell: placed, unit: unit))
        return placed
    }

    /// 스크린샷용: 적 수를 원하는 만큼 채운다
    public func debugSpawn(_ enemyId: String, count: Int, spread: Double = 30, hpScale: Double = 1, offset: Double = 0) {
        for index in 0..<count {
            spawn(SpawnEntry(enemyId: enemyId, hpMultiplier: (currentWave?.spawns.first?.hpMultiplier ?? 1) * hpScale),
                  at: offset + Double(index) * spread)
        }
    }

    // MARK: - 결과

    public var stars: Int {
        guard status == .victory else { return 0 }
        return StarRating.stars(victory: true, maxFieldRatio: stats.maxFieldRatio, time: time,
                                parTime: stage.parTime(rules: rules), rules: rules)
    }
}
