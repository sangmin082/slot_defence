/// 챕터 파라미터(stages.json)로 150개 스테이지와 무한·데일리 웨이브를 만든다.
public struct StageGenerator: Sendable {
    public let data: GameData

    public init(data: GameData) {
        self.data = data
    }

    public func isBossStage(_ stage: Int) -> Bool {
        stage % data.stages.bossEvery == 0 || stage == data.stagesPerChapter
    }

    public func campaign(chapter: Int, stage: Int) -> StageDefinition {
        let params = data.chapter(chapter)
        let override = data.stages.overrides.first { $0.chapter == chapter && $0.stage == stage }
        let seed = UInt64(chapter * 1000 + stage) &* 0x2545_F491_4F6C_DD1D
        var rng = SeededRandom(seed: seed)

        let waveCount = override?.waves ?? params.waves
        let stageHp = params.hpMultiplier * ipow(1 + params.hpGrowthPerStage, Double(stage - 1)) * (override?.hpScale ?? 1)
        let baseCount = override?.enemiesPerWave
            ?? Int((Double(params.enemiesPerWave) * (1 + params.enemiesGrowthPerStage * Double(stage - 1))).rounded())
        let isBoss = isBossStage(stage)
        let isChapterBoss = stage == data.stagesPerChapter
        let bossId = override?.bossId ?? (isChapterBoss ? params.chapterBossId : params.bossId)

        let ids = params.composition.keys.sorted()
        let weights = ids.map { params.composition[$0] ?? 0 }
        let cursable = data.symbols.filter { $0.kind == .unit }.map(\.id)

        var waves: [WaveDefinition] = []
        for number in 1...max(1, waveCount) {
            let hp = stageHp * (1 + params.hpGrowthPerWave * Double(number - 1))
            var spawns: [SpawnEntry] = (0..<baseCount).map { _ in
                SpawnEntry(enemyId: ids[rng.weightedIndex(weights)], hpMultiplier: hp)
            }
            let isLast = number == waveCount
            if params.eliteEvery > 0, number % params.eliteEvery == 0, !isLast {
                spawns.insert(SpawnEntry(enemyId: params.eliteId, hpMultiplier: hp, elite: true), at: spawns.count / 2)
            }
            if isBoss && isLast {
                spawns.append(SpawnEntry(enemyId: bossId, hpMultiplier: hp * params.bossHpMultiplier, elite: true))
            }
            let cursed = params.curseEvery > 0 && number % params.curseEvery == 0
            let speedy = params.speedWaveEvery > 0 && number % params.speedWaveEvery == 0
            waves.append(WaveDefinition(
                number: number,
                spawns: spawns,
                spawnInterval: params.spawnInterval,
                duration: params.waveDuration,
                speedMultiplier: params.speedMultiplier * (speedy ? params.speedWaveMultiplier : 1),
                goldMultiplier: params.goldMultiplier,
                sealedSymbol: cursed ? cursable[rng.nextInt(cursable.count)] : nil,
                hasBoss: isBoss && isLast,
                isSpeedWave: speedy
            ))
        }
        return StageDefinition(mode: .campaign(chapter: chapter, stage: stage), chapter: chapter,
                               isBossStage: isBoss, isChapterBoss: isChapterBoss, waves: waves,
                               endless: nil, seed: seed)
    }

    public func endless(seed: UInt64) -> StageDefinition {
        StageDefinition(mode: .endless, chapter: data.stages.endless.baseChapter, isBossStage: false,
                        isChapterBoss: false, waves: [], endless: data.stages.endless, seed: seed)
    }

    public func daily(seed: UInt64) -> StageDefinition {
        StageDefinition(mode: .daily(seed: seed), chapter: data.stages.daily.baseChapter, isBossStage: false,
                        isChapterBoss: false, waves: [], endless: data.stages.daily, seed: seed)
    }

    /// 주간 이벤트: 무한 모드처럼 끝없이, 이벤트의 적 구성으로
    public func event(week: Int, seed: UInt64) -> StageDefinition? {
        guard let event = data.events.event(week: week) else { return nil }
        var params = data.events.params
        params.composition = event.composition
        return StageDefinition(mode: .event(week: week), chapter: params.baseChapter, isBossStage: false,
                               isChapterBoss: false, waves: [], endless: params, seed: seed)
    }

    /// 보스 러시: 무한 모드처럼 끝없이, 매 웨이브 보스
    public func bossRush(seed: UInt64) -> StageDefinition? {
        guard let rush = data.stages.bossRush else { return nil }
        var params = rush.params
        params.bosses = rush.bosses
        return StageDefinition(mode: .bossRush, chapter: params.baseChapter, isBossStage: true,
                               isChapterBoss: false, waves: [], endless: params, seed: seed)
    }

    /// 무한·데일리의 n 번째 웨이브 (1부터)
    public func endlessWave(_ number: Int, params: EndlessParams, seed: UInt64) -> WaveDefinition {
        var rng = SeededRandom.derived(seed: seed, stream: 7, index: UInt64(number))
        let chapter = data.chapter(params.baseChapter)
        let hp = chapter.hpMultiplier * ipow(1 + params.hpGrowthPerWave, Double(number - 1))
        let count = Int((Double(params.enemiesPerWave) * (1 + params.enemiesGrowthPerWave * Double(number - 1))).rounded())
        let composition = params.composition ?? chapter.composition
        let ids = composition.keys.sorted()
        let weights = ids.map { composition[$0] ?? 0 }
        var spawns = (0..<max(1, count)).map { _ in
            SpawnEntry(enemyId: ids[rng.weightedIndex(weights)], hpMultiplier: hp)
        }
        let boss = params.bossEvery > 0 && number % params.bossEvery == 0
        if boss {
            let order = number / params.bossEvery
            let bossId: String
            if let bosses = params.bosses, !bosses.isEmpty {
                bossId = bosses[(order - 1) % bosses.count]
            } else {
                bossId = order % 3 == 0 ? chapter.chapterBossId : chapter.bossId
            }
            spawns.append(SpawnEntry(enemyId: bossId, hpMultiplier: hp * chapter.bossHpMultiplier, elite: true))
        }
        let speed = min(params.maxSpeedMultiplier, chapter.speedMultiplier * (1 + params.speedGrowthPerWave * Double(number - 1)))
        let cursable = data.symbols.filter { $0.kind == .unit }.map(\.id)
        let cursed = chapter.curseEvery > 0 && number % chapter.curseEvery == 0
        return WaveDefinition(number: number, spawns: spawns, spawnInterval: chapter.spawnInterval,
                              duration: chapter.waveDuration, speedMultiplier: speed,
                              goldMultiplier: chapter.goldMultiplier,
                              sealedSymbol: cursed ? cursable[rng.nextInt(cursable.count)] : nil,
                              hasBoss: boss, isSpeedWave: false)
    }
}

@inline(__always)
func ipow(_ base: Double, _ exponent: Double) -> Double {
    // Foundation 없이 쓰기 위한 정수 지수 거듭제곱 (지수는 항상 0 이상의 정수)
    var result = 1.0
    var count = Int(exponent)
    var factor = base
    while count > 0 {
        if count & 1 == 1 { result *= factor }
        factor *= factor
        count >>= 1
    }
    return result
}
