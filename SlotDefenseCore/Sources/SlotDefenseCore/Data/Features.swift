/// 전투를 덜 단조롭게 만드는 부가 규칙들. `features.json`, `blessings.json` 에서 읽는다.
public struct FeatureRules: Codable, Sendable, Equatable {
    public var fever: FeverRules
    public var synergy: [SynergyTier]
    public var goldGoblin: GoldGoblinRules
    public var blessing: BlessingSchedule
    public var combo: ComboRules
    public var checkIn: CheckInRules
    public var review: ReviewRules
    public var notifications: NotificationRules

    public init(fever: FeverRules, synergy: [SynergyTier], goldGoblin: GoldGoblinRules, blessing: BlessingSchedule,
                combo: ComboRules, checkIn: CheckInRules,
                review: ReviewRules = ReviewRules(minVictories: 5, cooldownDays: 60, maxPrompts: 3),
                notifications: NotificationRules = NotificationRules(hour: 19, comebackDays: [3, 7], weeklyEventHour: 12)) {
        self.review = review
        self.notifications = notifications
        self.fever = fever
        self.synergy = synergy
        self.goldGoblin = goldGoblin
        self.blessing = blessing
        self.combo = combo
        self.checkIn = checkIn
    }
}

/// 연속 처치: window 초 안에 다음 적을 잡으면 콤보가 이어진다
public struct ComboRules: Codable, Sendable, Equatable {
    public var window: Double
    /// 화면에 콤보를 보여 주기 시작하는 수
    public var showFrom: Int
    public var milestones: [ComboMilestone]
}

public struct ComboMilestone: Codable, Sendable, Equatable {
    public var count: Int
    public var gold: Int
}

/// 출석 보상: 하루 한 번, 받은 날 수에 따라 순환 (연속 아니어도 이어짐)
public struct CheckInRules: Codable, Sendable, Equatable {
    public var gems: [Int]
}

/// 처치로 게이지를 채우면 잠깐 공격 속도가 오르고 스핀이 싸진다
public struct FeverRules: Codable, Sendable, Equatable {
    /// 0 이면 피버 없음
    public var maxPoints: Double
    public var pointsNormal: Double
    public var pointsElite: Double
    public var pointsBoss: Double
    public var duration: Double
    public var attackSpeedMultiplier: Double
    public var spinDiscount: Int
}

/// 같은 유닛(일반 유닛)이 이 수 이상이면 그 유닛 공격력 보너스
public struct SynergyTier: Codable, Sendable, Equatable {
    public var count: Int
    public var damageBonus: Double
}

/// 가끔 나타나 한 바퀴만 돌고 달아나는 보물 적
public struct GoldGoblinRules: Codable, Sendable, Equatable {
    public var enemyId: String
    public var minWave: Int
    /// 웨이브 시작마다 등장 확률 (보스 웨이브 제외)
    public var chance: Double
    public var goldBase: Int
    public var goldPerWave: Int
    /// 웨이브 시작 후 등장까지 시간(초)
    public var delay: Double
}

/// 축복 3택1 이 나오는 웨이브
public struct BlessingSchedule: Codable, Sendable, Equatable {
    /// 0 이면 축복 없음
    public var firstWave: Int
    public var every: Int
    public var choices: Int
}

public enum BlessingKind: String, Codable, Sendable {
    /// 특정 유닛 공격력 +value (비율)
    case unitDamage
    /// 모든 유닛 공격력 +value
    case allDamage
    /// 모든 유닛 공격 속도 +value
    case allSpeed
    /// 모든 유닛 사거리 +value
    case range
    /// 스핀 비용 -value
    case spinDiscount
    /// 즉시 골드 +value
    case gold
    /// 적 처치 골드 +value
    case killGold
}

public struct BlessingDef: Codable, Sendable, Identifiable, Equatable {
    public var id: String
    public var nameKo: String
    public var nameEn: String
    public var kind: BlessingKind
    public var value: Double
    public var unitId: String?
    /// 같은 축복을 여러 번 고를 수 있는지
    public var stackable: Bool

    public init(id: String, nameKo: String, nameEn: String, kind: BlessingKind, value: Double, unitId: String? = nil,
                stackable: Bool = true) {
        self.id = id
        self.nameKo = nameKo
        self.nameEn = nameEn
        self.kind = kind
        self.value = value
        self.unitId = unitId
        self.stackable = stackable
    }
}

extension FeatureRules {
    /// 조합 보너스: 개수에 맞는 가장 높은 단계
    public func synergyBonus(count: Int) -> Double {
        synergy.filter { count >= $0.count }.map(\.damageBonus).max() ?? 0
    }

    /// 다음 단계까지 필요한 수 (없으면 nil)
    public func nextSynergyCount(after count: Int) -> Int? {
        synergy.map(\.count).filter { $0 > count }.min()
    }
}
