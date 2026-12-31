import Foundation

// MARK: - 유닛

public enum UnitRole: String, Codable, Sendable {
    case melee        // 검사: 단일 근접
    case ranged       // 궁수: 단일 원거리
    case splash       // 마법사: 광역
    case slowSplash   // 폭탄병: 광역 + 둔화
    case mythicNuke   // 신화: 주기적으로 필드 전체 공격
    case mythicBuff   // 신화: 아군 공속 버프 + 공격
    case mythicFreeze // 신화: 주기적으로 모든 적 빙결
    case mythicExecute // 신화: 체력이 낮은 적 처형
    case mythicChain  // 신화: 주기적으로 체력 높은 적 여럿에게 번개
    case mythicPierce // 신화: 방패 무시 + 보스 추가 피해
}

public struct UnitDef: Codable, Sendable, Identifiable, Equatable {
    public var id: String
    public var emoji: String
    public var nameKo: String
    public var nameEn: String
    public var role: UnitRole
    public var mythic: Bool
    /// 신화: 이 챕터의 챕터 보스를 처치하면 해금
    public var unlockChapter: Int?
    public var damage: Double
    public var attackInterval: Double
    public var range: Double
    public var splashRadius: Double
    /// 둔화 시 이동 속도 배율 (0.6 = 40% 감소)
    public var slowFactor: Double
    public var slowDuration: Double
    public var canHitFlying: Bool
    /// 신화 스킬 주기(초)와 위력
    public var skillInterval: Double?
    public var skillPower: Double?
    /// 신화 연쇄 번개: 맞힐 적 수
    public var skillTargets: Int?
    /// 영웅 특성: 이 등급부터 생기는 특수 능력
    public var trait: UnitTrait?

    /// 이 등급에서 특성이 켜져 있는지
    public func activeTrait(grade: Int) -> UnitTrait? {
        guard let trait, grade >= trait.minGrade else { return nil }
        return trait
    }
}

public enum UnitTraitKind: String, Codable, Sendable {
    /// 근접 공격이 대상 주변 반경 value 의 적도 벤다
    case cleave
    /// 화살을 value 마리 더 쏜다
    case multishot
    /// 광역 반경 × value
    case wideSplash
    /// 맞은 적(보스 제외)을 value 초 기절
    case stun
}

public struct UnitTrait: Codable, Sendable, Equatable {
    public var kind: UnitTraitKind
    public var minGrade: Int
    public var value: Double
}

// MARK: - 슬롯 심볼

public enum SymbolKind: String, Codable, Sendable {
    case unit, coin, wild, seven
}

public struct SymbolDef: Codable, Sendable, Identifiable, Equatable {
    public var id: String
    public var emoji: String
    public var kind: SymbolKind
    public var unitId: String?
    public var weight: Double
    public var unlockChapter: Int
}

// MARK: - 적

public struct EnemyDef: Codable, Sendable, Identifiable, Equatable {
    public var id: String
    public var emoji: String
    public var hp: Double
    public var speed: Double
    public var gold: Int
    /// 적 수 제한 계산 시 몇 마리로 칠지 (보스는 크게)
    public var countWeight: Int
    public var flying: Bool
    /// 방어막: 먼저 깎이는 추가 체력 비율 (체력 대비)
    public var shieldRatio: Double
    public var splitInto: String?
    public var splitCount: Int
    /// 초당 최대 체력 대비 회복 비율
    public var regenPerSecond: Double
    public var boss: Bool
    public var scale: Double
    /// 몇 바퀴 돈 뒤 달아나는지 (황금 고블린). nil 이면 계속 돈다.
    public var escapeAfterLaps: Double?
}

// MARK: - 규칙(전역 수치)

public struct GameRules: Codable, Sendable, Equatable {
    public var enemyLimit: Int
    public var startGold: Int
    public var spinBaseCost: Int
    public var spinCostStep: Int
    public var spinCostMax: Int
    public var holdCostMultiplier: Double
    public var pityThreshold: Int
    public var coinGold: Int
    public var coinTripleGold: Int
    public var gradeDamageMultiplier: [Double]
    public var gradeSpeedMultiplier: [Double]
    public var sellRefund: [Int]
    public var gridColumns: Int
    public var gridRows: Int
    public var fieldWidth: Double
    public var fieldHeight: Double
    public var pathInset: Double
    public var cellSize: Double
    public var waveClearBonusBase: Int
    public var waveClearBonusPerWave: Int
    public var freeSpinsPerStage: Int
    public var reviveKill: Int
    public var reviveGold: Int
    /// 마지막 웨이브가 모두 나온 뒤 남은 적을 처치해야 하는 시간(초)
    public var finalWaveTimeLimit: Double
    /// 3별 기준 시간 = 웨이브 총 시간 + 이 값
    public var parTimeBuffer: Double
    public var twoStarRatio: Double
    public var threeStarRatio: Double
    /// 슬롯 결과 777 의 보상 등급, 2개 일치 7 의 보상 등급
    public var sevenTripleGrade: Int
    public var sevenPairGrade: Int
    public var maxGrade: Int
    /// 마법사·폭탄병(광역)이 방어막에 주는 피해 배율
    public var shieldSplashMultiplier: Double
    /// 엘리트·보스가 처치될 때 추가 골드 배율
    public var eliteGoldMultiplier: Double
    /// 무한·데일리에서 적이 비었을 때 다음 웨이브를 당겨 시작하기까지 기다리는 시간
    public var earlyWaveDelay: Double
    /// HOLD 가 해금되는 챕터
    public var holdUnlockChapter: Int
    /// 스테이지 1 첫 스핀에서 3개 일치로 확정되는 유닛
    public var tutorialFirstSpinUnit: String
}

// MARK: - 스테이지 파라미터

public struct ChapterParams: Codable, Sendable, Equatable {
    public var chapter: Int
    public var nameKo: String
    public var nameEn: String
    public var feature: String
    public var waves: Int
    public var hpMultiplier: Double
    /// 스테이지(1~15)마다 체력 배율 증가
    public var hpGrowthPerStage: Double
    /// 웨이브마다 체력 증가 (선형 비율)
    public var hpGrowthPerWave: Double
    public var enemiesPerWave: Int
    public var enemiesGrowthPerStage: Double
    public var spawnInterval: Double
    public var waveDuration: Double
    public var speedMultiplier: Double
    public var goldMultiplier: Double
    /// 적 id → 가중치
    public var composition: [String: Double]
    public var bossId: String
    public var chapterBossId: String
    public var bossHpMultiplier: Double
    /// 웨이브 중간 엘리트(미니 보스) 주기. 0 이면 없음
    public var eliteEvery: Int
    public var eliteId: String
    /// 심볼 저주 웨이브 주기 (0 = 없음)
    public var curseEvery: Int
    /// 속도 증가 웨이브 주기 (0 = 없음)
    public var speedWaveEvery: Int
    public var speedWaveMultiplier: Double
}

public struct StageOverride: Codable, Sendable, Equatable {
    public var chapter: Int
    public var stage: Int
    public var waves: Int?
    public var hpScale: Double?
    public var bossId: String?
    public var enemiesPerWave: Int?
}

public struct EndlessParams: Codable, Sendable, Equatable {
    public var baseChapter: Int
    public var hpGrowthPerWave: Double
    public var enemiesPerWave: Int
    public var enemiesGrowthPerWave: Double
    public var bossEvery: Int
    public var speedGrowthPerWave: Double
    public var maxSpeedMultiplier: Double
    /// 적 구성 덮어쓰기 (주간 이벤트). 없으면 baseChapter 의 구성
    public var composition: [String: Double]? = nil
    /// 보스 차례 덮어쓰기 (보스 러시). 있으면 bossEvery 마다 이 순서로 나온다
    public var bosses: [String]? = nil
}

public struct StageTable: Codable, Sendable, Equatable {
    public var stagesPerChapter: Int
    public var bossEvery: Int
    public var chapters: [ChapterParams]
    public var overrides: [StageOverride]
    public var endless: EndlessParams
    public var daily: EndlessParams
    /// 무한 모드 해금 챕터 (이 챕터 클리어 시)
    public var endlessUnlockChapter: Int
    public var bossRush: BossRushParams? = nil
}

// MARK: - 강화

public struct UnitUpgradeParams: Codable, Sendable, Equatable {
    public var maxLevel: Int
    public var damagePerLevel: Double
    public var speedPerLevel: Double
    public var costBase: Double
    public var costGrowth: Double
    /// 최대 레벨 이후 각성 (없으면 각성 없음)
    public var awakening: AwakeningParams? = nil
}

public struct AwakeningParams: Codable, Sendable, Equatable {
    /// 단계별 보석 비용 (개수 = 최대 단계)
    public var costs: [Int]
    /// 단계마다 공격력·공격 속도 증가
    public var damagePerStage: Double
    public var speedPerStage: Double
}

/// 보스 러시: 매 웨이브 보스가 나온다. 쓰러뜨린 보스 수로 겨룬다
public struct BossRushParams: Codable, Sendable, Equatable {
    /// 이 챕터를 깨면 열린다
    public var unlockChapter: Int
    public var gemsPerBoss: Double
    /// 차례로 나올 보스 (enemies.json id)
    public var bosses: [String]
    public var params: EndlessParams
}

public enum SlotUpgradeKind: String, Codable, Sendable, CaseIterable {
    case startGold, spinDiscount, pityReduce, coinBonus
}

public struct SlotUpgradeParams: Codable, Sendable, Equatable, Identifiable {
    public var id: SlotUpgradeKind
    public var emoji: String
    public var nameKo: String
    public var nameEn: String
    public var maxLevel: Int
    public var valuePerLevel: Double
    public var costBase: Double
    public var costGrowth: Double
}

public struct GemRewards: Codable, Sendable, Equatable {
    public var firstClearBase: Int
    public var firstClearPerChapter: Int
    public var perNewStar: Int
    public var bossStageBonus: Int
    public var freeGemsAd: Int
    public var freeGemsAdPerDay: Int
    public var endlessPerWave: Double
    public var dailyChallengePerWave: Double
}

public struct UpgradeTable: Codable, Sendable, Equatable {
    public var unit: UnitUpgradeParams
    public var slot: [SlotUpgradeParams]
    public var gems: GemRewards
}

// MARK: - 일일 미션

public enum MissionKind: String, Codable, Sendable {
    case spins, triples, jackpots, stageClears, merges, kills, mythicSummons, holdSpins, gemsSpent
    case goldGoblins, fevers, blessings, bestCombo
}

public struct MissionDef: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var kind: MissionKind
    public var target: Int
    public var reward: Int
    public var textKo: String
    public var textEn: String
}

public struct MissionTable: Codable, Sendable, Equatable {
    public var dailyCount: Int
    public var pool: [MissionDef]
}

// MARK: - 묶음

/// 모든 밸런스 데이터. `Resources/Data/*.json` 에서 읽는다.
public struct GameData: Sendable {
    public var rules: GameRules
    public var units: [UnitDef]
    public var symbols: [SymbolDef]
    public var enemies: [EnemyDef]
    public var stages: StageTable
    public var upgrades: UpgradeTable
    public var missions: MissionTable
    public var features: FeatureRules
    public var blessings: [BlessingDef]
    public var achievements: [AchievementDef]
    public var events: EventTable
    public var skins: [SkinDef]

    public init(rules: GameRules, units: [UnitDef], symbols: [SymbolDef], enemies: [EnemyDef],
                stages: StageTable, upgrades: UpgradeTable, missions: MissionTable,
                features: FeatureRules, blessings: [BlessingDef], achievements: [AchievementDef] = [],
                events: EventTable? = nil, skins: [SkinDef] = []) {
        self.achievements = achievements
        self.events = events ?? EventTable(params: stages.endless, gemsPerWave: 0, events: [])
        self.skins = skins
        self.features = features
        self.blessings = blessings
        self.rules = rules
        self.units = units
        self.symbols = symbols
        self.enemies = enemies
        self.stages = stages
        self.upgrades = upgrades
        self.missions = missions
    }

    public func unit(_ id: String) -> UnitDef? { units.first { $0.id == id } }
    public func enemy(_ id: String) -> EnemyDef? { enemies.first { $0.id == id } }
    public func symbol(_ id: String) -> SymbolDef? { symbols.first { $0.id == id } }
    public func blessing(_ id: String) -> BlessingDef? { blessings.first { $0.id == id } }
    public func skin(_ id: String) -> SkinDef? { skins.first { $0.id == id } }
    public func achievement(_ id: String) -> AchievementDef? { achievements.first { $0.id == id } }
    public var baseUnits: [UnitDef] { units.filter { !$0.mythic } }
    public var mythicUnits: [UnitDef] { units.filter { $0.mythic } }
    public func chapter(_ number: Int) -> ChapterParams {
        stages.chapters.first { $0.chapter == number } ?? stages.chapters[stages.chapters.count - 1]
    }
    public var chapterCount: Int { stages.chapters.count }
    public var stagesPerChapter: Int { stages.stagesPerChapter }
}

public enum GameDataError: Error, CustomStringConvertible {
    case missingFile(String)
    case invalid(String)

    public var description: String {
        switch self {
        case .missingFile(let name): return "데이터 파일 없음: \(name)"
        case .invalid(let message): return "데이터 오류: \(message)"
        }
    }
}

extension GameData {
    private struct UnitsFile: Codable { var units: [UnitDef] }
    private struct SymbolsFile: Codable { var symbols: [SymbolDef] }
    private struct EnemiesFile: Codable { var enemies: [EnemyDef] }
    private struct BlessingsFile: Codable { var blessings: [BlessingDef] }
    private struct AchievementsFile: Codable { var achievements: [AchievementDef] }
    private struct SkinsFile: Codable { var skins: [SkinDef] }

    /// 패키지에 들어 있는 기본 데이터
    public static func bundled() throws -> GameData {
        guard let url = Bundle.module.url(forResource: "Data", withExtension: nil) else {
            throw GameDataError.missingFile("Data")
        }
        return try load(directory: url)
    }

    /// 디렉터리에서 읽는다 (밸런스 시뮬레이터가 수정한 JSON 을 시험할 때도 사용)
    public static func load(directory: URL) throws -> GameData {
        func read<T: Decodable>(_ name: String, as type: T.Type) throws -> T {
            let url = directory.appendingPathComponent(name)
            guard let data = try? Data(contentsOf: url) else { throw GameDataError.missingFile(name) }
            do {
                return try JSONDecoder().decode(T.self, from: data)
            } catch {
                throw GameDataError.invalid("\(name): \(error)")
            }
        }
        let game = GameData(
            rules: try read("rules.json", as: GameRules.self),
            units: try read("units.json", as: UnitsFile.self).units,
            symbols: try read("symbols.json", as: SymbolsFile.self).symbols,
            enemies: try read("enemies.json", as: EnemiesFile.self).enemies,
            stages: try read("stages.json", as: StageTable.self),
            upgrades: try read("upgrades.json", as: UpgradeTable.self),
            missions: try read("missions.json", as: MissionTable.self),
            features: try read("features.json", as: FeatureRules.self),
            blessings: try read("blessings.json", as: BlessingsFile.self).blessings,
            achievements: try read("achievements.json", as: AchievementsFile.self).achievements,
            events: try read("events.json", as: EventTable.self),
            skins: try read("skins.json", as: SkinsFile.self).skins
        )
        try game.validate()
        return game
    }

    /// 데이터끼리 참조가 맞는지 확인한다
    public func validate() throws {
        for symbol in symbols where symbol.kind == .unit {
            guard let unitId = symbol.unitId, unit(unitId) != nil else {
                throw GameDataError.invalid("심볼 \(symbol.id) 의 유닛이 없습니다")
            }
        }
        if let rush = stages.bossRush {
            let ids = rush.bosses + Array(rush.params.composition?.keys ?? [:].keys)
            for id in ids where enemy(id) == nil {
                throw GameDataError.invalid("보스 러시의 적 \(id) 이 없습니다")
            }
            if rush.bosses.isEmpty || rush.params.bossEvery != 1 {
                throw GameDataError.invalid("보스 러시 설정이 잘못되었습니다")
            }
        }
        if let awakening = upgrades.unit.awakening, awakening.costs.contains(where: { $0 <= 0 }) {
            throw GameDataError.invalid("각성 비용이 잘못되었습니다")
        }
        for chapter in stages.chapters {
            for id in chapter.composition.keys + [chapter.bossId, chapter.chapterBossId, chapter.eliteId] where enemy(id) == nil {
                throw GameDataError.invalid("챕터 \(chapter.chapter) 의 적 \(id) 이 없습니다")
            }
        }
        for enemy in enemies {
            if let child = enemy.splitInto, self.enemy(child) == nil {
                throw GameDataError.invalid("적 \(enemy.id) 의 분열 대상 \(child) 이 없습니다")
            }
        }
        if rules.gradeDamageMultiplier.count < rules.maxGrade || rules.sellRefund.count < rules.maxGrade {
            throw GameDataError.invalid("등급별 배율 개수가 부족합니다")
        }
        if enemy(features.goldGoblin.enemyId) == nil {
            throw GameDataError.invalid("황금 고블린 \(features.goldGoblin.enemyId) 이 없습니다")
        }
        for blessing in blessings {
            if blessing.kind == .unitDamage, blessing.unitId.flatMap(unit) == nil {
                throw GameDataError.invalid("축복 \(blessing.id) 의 유닛이 없습니다")
            }
        }
        if features.fever.maxPoints > 0 && features.fever.duration <= 0 {
            throw GameDataError.invalid("피버 지속 시간이 0 입니다")
        }
        if features.blessing.firstWave > 0 && (features.blessing.every < 1 || features.blessing.choices < 1) {
            throw GameDataError.invalid("축복 일정이 잘못되었습니다")
        }
        if Set(achievements.map(\.id)).count != achievements.count {
            throw GameDataError.invalid("업적 id 가 겹칩니다")
        }
        if achievements.reduce(0, { $0 + $1.points }) > 1000 || achievements.contains(where: { $0.points < 1 || $0.points > 100 }) {
            throw GameDataError.invalid("업적 포인트는 1~100, 합계 1000 이하여야 합니다")
        }
        for event in events.events {
            for id in event.composition.keys where enemy(id) == nil {
                throw GameDataError.invalid("이벤트 \(event.id) 의 적 \(id) 이 없습니다")
            }
            for id in event.symbolWeights.keys where symbol(id) == nil {
                throw GameDataError.invalid("이벤트 \(event.id) 의 심볼 \(id) 이 없습니다")
            }
            if event.composition.isEmpty || event.blessingChoices < 1 {
                throw GameDataError.invalid("이벤트 \(event.id) 설정이 잘못되었습니다")
            }
            for id in event.milestones.compactMap(\.skin) where skin(id)?.isEventOnly != true {
                throw GameDataError.invalid("이벤트 \(event.id) 의 보상 스킨 \(id) 이 없습니다")
            }
        }
        for skin in skins where unit(skin.unitId) == nil || (skin.price <= 0 && !skin.isEventOnly && skin.pack == nil)
            || (skin.isEventOnly && skin.pack != nil) {
            throw GameDataError.invalid("스킨 \(skin.id) 설정이 잘못되었습니다")
        }
        for unit in units where unit.role == .mythicChain && (unit.skillInterval == nil || (unit.skillTargets ?? 0) < 1) {
            throw GameDataError.invalid("신화 \(unit.id) 의 연쇄 번개 설정이 없습니다")
        }
        if unit(rules.tutorialFirstSpinUnit) == nil {
            throw GameDataError.invalid("튜토리얼 유닛이 없습니다")
        }
    }
}
