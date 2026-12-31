public struct SpawnEntry: Equatable, Sendable {
    public var enemyId: String
    public var hpMultiplier: Double
    public var elite: Bool

    public init(enemyId: String, hpMultiplier: Double, elite: Bool = false) {
        self.enemyId = enemyId
        self.hpMultiplier = hpMultiplier
        self.elite = elite
    }
}

public struct WaveDefinition: Equatable, Sendable {
    public var number: Int
    public var spawns: [SpawnEntry]
    public var spawnInterval: Double
    public var duration: Double
    public var speedMultiplier: Double
    public var goldMultiplier: Double
    /// 이 웨이브 동안 봉인되는 심볼
    public var sealedSymbol: String?
    public var hasBoss: Bool
    public var isSpeedWave: Bool
}

public enum StageMode: Equatable, Sendable {
    case campaign(chapter: Int, stage: Int)
    case endless
    case daily(seed: UInt64)
    /// 주간 이벤트 (주 번호)
    case event(week: Int)
    /// 보스 러시
    case bossRush
}

/// 전투 한 판의 정의. 캠페인은 웨이브가 정해져 있고, 무한·데일리는 필요할 때 만든다.
public struct StageDefinition: Equatable, Sendable {
    public var mode: StageMode
    public var chapter: Int
    public var isBossStage: Bool
    public var isChapterBoss: Bool
    /// 캠페인 웨이브 (무한·데일리는 비어 있음)
    public var waves: [WaveDefinition]
    public var endless: EndlessParams?
    public var seed: UInt64

    public var isEndless: Bool { endless != nil }
    public var totalWaves: Int? { isEndless ? nil : waves.count }

    /// 3별 기준 시간
    public func parTime(rules: GameRules) -> Double {
        waves.reduce(0) { $0 + $1.duration } + rules.parTimeBuffer
    }

    public var title: String {
        switch mode {
        case .campaign(let chapter, let stage): return "\(chapter)-\(stage)"
        case .endless: return "∞"
        case .daily: return "Daily"
        case .event: return "Event"
        case .bossRush: return "Boss Rush"
        }
    }
}
