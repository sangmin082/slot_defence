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
    /// 이 거리를 넘으면 달아난다 (황금 고블린)
    public var escapeDistance: Double?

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
    /// 주간 이벤트 규칙
    public var enemyHpMultiplier: Double = 1
    public var enemySpeedMultiplier: Double = 1
    public var goldMultiplier: Double = 1
    /// 심볼 등장 가중치 덮어쓰기
    public var symbolWeights: [String: Double] = [:]
    /// 축복 선택지 수 덮어쓰기
    public var blessingChoices: Int?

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
    /// 축복 3택1 제시 (UI 는 고를 때까지 멈춘다)
    case blessingOffered([BlessingDef])
    case blessingChosen(BlessingDef)
    case feverStarted
    case feverEnded
    case goldGoblinAppeared(id: Int)
    /// 연속 처치 단계 달성 (골드 보너스)
    case comboMilestone(count: Int, gold: Int)
    case enemyEscaped(id: Int)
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
    public var fevers = 0
    public var goldGoblinsCaught = 0
    public var blessingsChosen = 0
    public var bestCombo = 0
    /// 도감용: 적 종류별 처치 수, 유닛별 최고 등급
    public var killsByEnemy: [String: Int] = [:]
    public var bestGradeByUnit: [String: Int] = [:]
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
    /// 축복·황금 고블린 전용 난수 (기존 전투 난수 순서를 흔들지 않도록 분리)
    private var featureRng: SeededRandom
    private var goblinTimer: Double?

    // MARK: 축복·피버·조합 상태
    public private(set) var blessingOffer: [BlessingDef] = []
    public private(set) var chosenBlessings: [BlessingDef] = []
    public private(set) var feverPoints: Double = 0
    public private(set) var feverTimer: Double = 0
    public var isFever: Bool { feverTimer > 0 }
    public var feverRatio: Double {
        let max = data.features.fever.maxPoints
        return max > 0 ? min(1, feverPoints / max) : 0
    }
    private var blessingUnitDamage: [String: Double] = [:]
    private var blessingAllDamage = 0.0
    private var blessingSpeed = 0.0
    private var blessingRange = 0.0
    private var blessingKillGold = 0
    private var synergyCache: [String: Double] = [:]
    /// 연속 처치
    public private(set) var combo = 0
    private var comboTimer = 0.0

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
        featureRng = SeededRandom.derived(seed: battleSeed, stream: 4, index: 0)
        let symbolChapter = stage.isEndless ? data.chapterCount : stage.chapter
        slot = SlotMachine(data: data, seed: battleSeed, chapter: symbolChapter, coinBonus: modifiers.coinBonus,
                           spinDiscount: modifiers.spinDiscount, pityReduce: modifiers.pityReduce,
                           holdUnlocked: modifiers.holdUnlocked)
        slot.weightOverrides = modifiers.symbolWeights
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
                stats.bestGradeByUnit[unitId] = max(stats.bestGradeByUnit[unitId] ?? 0, grade)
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
            stats.bestGradeByUnit[merged.unit.unitId] = max(stats.bestGradeByUnit[merged.unit.unitId] ?? 0, merged.unit.grade)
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
        for index in order where removed < rules.reviveKill && enemies[index].escapeDistance == nil {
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
        updateGoblin(dt)
        updateFever(dt)
        if comboTimer > 0 {
            comboTimer -= dt
            if comboTimer <= 0 { combo = 0 }
        }
        moveEnemies(dt)
        removeEscaped()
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
        // 아직 안 나온 황금 고블린은 이 웨이브로 넘기지 않는다
        goblinTimer = nil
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
        rollGoldGoblin(wave)
        offerBlessingsIfDue(number)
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
        let hp = def.hp * entry.hpMultiplier * modifiers.enemyHpMultiplier
        let enemy = EnemyInstance(
            id: nextEnemyId, defId: def.id, hp: hp, maxHp: hp,
            shield: hp * def.shieldRatio, maxShield: hp * def.shieldRatio,
            baseSpeed: def.speed * (currentWave?.speedMultiplier ?? 1) * modifiers.enemySpeedMultiplier, distance: distance,
            flying: def.flying, countWeight: def.countWeight,
            gold: Int((Double(def.gold) * (currentWave?.goldMultiplier ?? 1) * modifiers.goldMultiplier
                * (entry.elite || def.boss ? rules.eliteGoldMultiplier : 1)).rounded()),
            regenPerSecond: def.regenPerSecond, boss: def.boss, elite: entry.elite,
            splitInto: def.splitInto, splitCount: def.splitCount, hpMultiplier: entry.hpMultiplier, scale: def.scale,
            escapeDistance: def.escapeAfterLaps.map { distance + $0 * path.perimeter })
        nextEnemyId += 1
        enemies.append(enemy)
        emit(.enemySpawned(id: enemy.id))
    }

    // MARK: - 황금 고블린

    private func rollGoldGoblin(_ wave: WaveDefinition) {
        let rules = data.features.goldGoblin
        guard !wave.hasBoss, waveNumber >= rules.minWave, rules.chance > 0 else { return }
        if featureRng.nextDouble() < rules.chance { goblinTimer = rules.delay }
    }

    private func updateGoblin(_ dt: Double) {
        guard var timer = goblinTimer else { return }
        timer -= dt
        goblinTimer = timer
        if timer <= 0 {
            goblinTimer = nil
            spawnGoldGoblin()
        }
    }

    private func spawnGoldGoblin() {
        let rules = data.features.goldGoblin
        let hpMultiplier = currentWave?.spawns.first?.hpMultiplier ?? 1
        spawn(SpawnEntry(enemyId: rules.enemyId, hpMultiplier: hpMultiplier), at: 0)
        guard let index = enemies.indices.last else { return }
        enemies[index].gold = rules.goldBase + rules.goldPerWave * waveNumber
        emit(.goldGoblinAppeared(id: enemies[index].id))
    }

    private func removeEscaped() {
        func escaping(_ enemy: EnemyInstance) -> Bool {
            guard enemy.hp > 0, let limit = enemy.escapeDistance else { return false }
            return enemy.distance >= limit
        }
        guard enemies.contains(where: escaping) else { return }
        for enemy in enemies where escaping(enemy) { emit(.enemyEscaped(id: enemy.id)) }
        enemies.removeAll(where: escaping)
    }

    // MARK: - 콤보

    private func addCombo() {
        let rules = data.features.combo
        combo = comboTimer > 0 ? combo + 1 : 1
        comboTimer = rules.window
        stats.bestCombo = max(stats.bestCombo, combo)
        if let milestone = rules.milestones.first(where: { $0.count == combo }) {
            addGold(milestone.gold)
            emit(.comboMilestone(count: combo, gold: milestone.gold))
        }
    }

    // MARK: - 피버

    private func addFever(_ enemy: EnemyInstance) {
        let rules = data.features.fever
        guard rules.maxPoints > 0, !isFever else { return }
        feverPoints += enemy.boss ? rules.pointsBoss : (enemy.elite ? rules.pointsElite : rules.pointsNormal)
        if feverPoints >= rules.maxPoints { startFever() }
    }

    private func startFever() {
        let rules = data.features.fever
        guard rules.maxPoints > 0, !isFever else { return }
        feverPoints = rules.maxPoints
        feverTimer = rules.duration
        slot.spinDiscount += rules.spinDiscount
        stats.fevers += 1
        emit(.feverStarted)
    }

    private func updateFever(_ dt: Double) {
        guard feverTimer > 0 else { return }
        let rules = data.features.fever
        feverTimer -= dt
        feverPoints = rules.maxPoints * max(0, feverTimer / rules.duration)
        if feverTimer <= 0 {
            feverTimer = 0
            feverPoints = 0
            slot.spinDiscount -= rules.spinDiscount
            emit(.feverEnded)
        }
    }

    // MARK: - 축복

    func offerBlessingsIfDue(_ wave: Int) {
        let schedule = data.features.blessing
        guard schedule.firstWave > 0, wave >= schedule.firstWave,
              (wave - schedule.firstWave) % schedule.every == 0, blessingOffer.isEmpty else { return }
        let taken = Set(chosenBlessings.map(\.id))
        var pool = data.blessings.filter { $0.stackable || !taken.contains($0.id) }
        var offer: [BlessingDef] = []
        while offer.count < (modifiers.blessingChoices ?? schedule.choices), !pool.isEmpty {
            let index = Int(featureRng.nextDouble() * Double(pool.count)) % pool.count
            offer.append(pool.remove(at: index))
        }
        guard !offer.isEmpty else { return }
        blessingOffer = offer
        emit(.blessingOffered(offer))
    }

    /// 제시된 축복 중 하나를 고른다
    @discardableResult
    public func chooseBlessing(_ id: String) -> Bool {
        guard let blessing = blessingOffer.first(where: { $0.id == id }) else { return false }
        blessingOffer = []
        chosenBlessings.append(blessing)
        stats.blessingsChosen += 1
        switch blessing.kind {
        case .unitDamage:
            if let unitId = blessing.unitId { blessingUnitDamage[unitId, default: 0] += blessing.value }
        case .allDamage: blessingAllDamage += blessing.value
        case .allSpeed: blessingSpeed += blessing.value
        case .range: blessingRange += blessing.value
        case .spinDiscount: slot.spinDiscount += Int(blessing.value)
        case .gold: addGold(Int(blessing.value))
        case .killGold: blessingKillGold += Int(blessing.value)
        }
        emit(.blessingChosen(blessing))
        return true
    }

    /// 축복으로 오른 공격력 배율 (해당 유닛 + 전체)
    public func blessingDamageMultiplier(for unitId: String) -> Double {
        1 + (blessingUnitDamage[unitId] ?? 0) + blessingAllDamage
    }

    public var blessingSpeedMultiplier: Double { 1 + blessingSpeed }
    public var blessingRangeMultiplier: Double { 1 + blessingRange }

    // MARK: - 조합 보너스

    /// 일반 유닛 종류별 마리 수
    public var unitCounts: [String: Int] {
        var counts: [String: Int] = [:]
        for (_, unit) in grid.units where data.unit(unit.unitId)?.mythic == false {
            counts[unit.unitId, default: 0] += 1
        }
        return counts
    }

    /// 조합 보너스 (공격력 +비율)
    public func synergyBonus(for unitId: String) -> Double {
        data.features.synergyBonus(count: unitCounts[unitId] ?? 0)
    }

    private func refreshSynergy() {
        synergyCache = unitCounts.mapValues { data.features.synergyBonus(count: $0) }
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
        let multiplier = (modifiers.unitDamage[def.id] ?? 1) * blessingDamageMultiplier(for: def.id)
            * (1 + (synergyCache[def.id] ?? 0))
        return UnitStats.damage(def, grade: grade, rules: rules, damageMultiplier: multiplier)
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
        let buff = attackSpeedBuff() * blessingSpeedMultiplier * (isFever ? data.features.fever.attackSpeedMultiplier : 1)
        refreshSynergy()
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
    private func findTarget(from position: Point, def: UnitDef, excluding: Set<Int> = []) -> Int? {
        let range = def.range * blessingRangeMultiplier
        let rangeSquared = range * range
        var best: Int?
        var bestDistance = -Double.infinity
        for index in enemies.indices where enemies[index].hp > 0 && !excluding.contains(index) {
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
        let trait = def.activeTrait(grade: unit.grade)
        strike(def, damage: damage, target: target, unit: unit, cell: cell, trait: trait)
        // 영웅 특성: 연사 — 다른 적에게 추가 화살
        if let trait, trait.kind == .multishot {
            var used: Set<Int> = [target]
            for _ in 0..<Int(trait.value) {
                guard let extra = findTarget(from: unitPositions[cell], def: def, excluding: used) else { break }
                used.insert(extra)
                strike(def, damage: damage, target: extra, unit: unit, cell: cell, trait: trait)
            }
        }
    }

    private func strike(_ def: UnitDef, damage: Double, target: Int, unit: UnitInstance, cell: Int, trait: UnitTrait?) {
        let targetPosition = enemyPositions[target]
        var splashRadius = def.splashRadius
        if let trait, trait.kind == .wideSplash { splashRadius *= trait.value }
        emit(.attack(unitInstanceId: unit.id, unitId: def.id, from: unitPositions[cell], to: targetPosition,
                     splash: splashRadius))
        if splashRadius > 0 {
            let radiusSquared = splashRadius * splashRadius
            for index in enemies.indices where enemies[index].hp > 0 {
                guard enemyPositions[index].distanceSquared(to: targetPosition) <= radiusSquared else { continue }
                if enemies[index].flying && !def.canHitFlying { continue }
                hit(index, damage, splash: true)
                if def.slowFactor < 1 {
                    enemies[index].slowFactor = min(enemies[index].slowFactor, def.slowFactor)
                    enemies[index].slowTimer = max(enemies[index].slowTimer, def.slowDuration)
                }
                if let trait, trait.kind == .stun, !enemies[index].boss {
                    enemies[index].frozenTimer = max(enemies[index].frozenTimer, trait.value)
                }
            }
            emit(.damage(position: targetPosition, amount: damage, critical: unit.grade >= 4))
        } else if def.role == .mythicPierce {
            // 창기사: 방패를 무시하고, 보스에게 추가 피해
            let bonus = enemies[target].boss ? 1 + (def.skillPower ?? 0) : 1
            hit(target, damage * bonus, splash: false, pierce: true)
            emit(.damage(position: targetPosition, amount: damage * bonus, critical: true))
        } else {
            hit(target, damage, splash: false)
            if def.role == .mythicExecute, let threshold = def.skillPower,
               enemies[target].hp > 0, !enemies[target].boss,
               enemies[target].hp / enemies[target].maxHp < threshold {
                enemies[target].hp = 0
                enemies[target].shield = 0
            }
            // 영웅 특성: 회전 베기 — 대상 주변 적도 벤다
            if let trait, trait.kind == .cleave {
                let radiusSquared = trait.value * trait.value
                for index in enemies.indices where index != target && enemies[index].hp > 0 {
                    if enemies[index].flying && !def.canHitFlying { continue }
                    if enemyPositions[index].distanceSquared(to: targetPosition) <= radiusSquared {
                        hit(index, damage, splash: false)
                    }
                }
            }
            emit(.damage(position: targetPosition, amount: damage, critical: unit.grade >= 4))
        }
    }

    private func hit(_ index: Int, _ amount: Double, splash: Bool, pierce: Bool = false) {
        var remaining = amount
        if enemies[index].shield > 0 && !pierce {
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
        case .mythicChain:
            // 폭풍 정령: 체력이 가장 많은 적 여럿에게 번개
            let power = damage * (def.skillPower ?? 1)
            let targets = enemies.indices.filter { enemies[$0].hp > 0 }
                .sorted { enemies[$0].hp > enemies[$1].hp }
                .prefix(def.skillTargets ?? 1)
            guard !targets.isEmpty else { return false }
            for index in targets {
                hit(index, power, splash: false)
                emit(.damage(position: enemyPositions[index], amount: power, critical: true))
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
            stats.killsByEnemy[enemy.defId, default: 0] += 1
            if enemy.boss { stats.bossKills += 1 }
            if enemy.escapeDistance != nil { stats.goldGoblinsCaught += 1 }
            let reward = enemy.gold + blessingKillGold
            addGold(reward)
            addFever(enemy)
            addCombo()
            emit(.enemyKilled(id: enemy.id, position: path.position(at: enemy.distance), gold: reward,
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
                if enemies.isEmpty && goblinTimer == nil {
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
        let cleared = spawnQueue.isEmpty && enemies.isEmpty && goblinTimer == nil && waveElapsed >= rules.earlyWaveDelay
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

    func offerForDebug(_ offer: [BlessingDef]) {
        blessingOffer = offer
        emit(.blessingOffered(offer))
    }

    func spawnGoldGoblinForDebug() { spawnGoldGoblin() }

    func startFeverForDebug() { startFever() }

    func setComboForDebug(_ value: Int) {
        combo = value
        comboTimer = 60
    }

    func fillFeverForDebug(_ ratio: Double) {
        feverPoints = data.features.fever.maxPoints * min(max(ratio, 0), 0.999)
    }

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
