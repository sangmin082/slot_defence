import Foundation

/// 유닛 한 개의 실제 능력치 (등급 배율·영구 강화 포함). 전투 계산과 정보 화면이 같은 식을 쓴다.
public struct UnitStats: Sendable, Equatable {
    /// 한 번 공격할 때 피해
    public var damage: Double
    /// 초당 공격 횟수
    public var attacksPerSecond: Double
    /// 한 마리에게 주는 초당 피해
    public var dps: Double
    public var range: Double
    /// 광역 반경 (0 = 단일 공격)
    public var splashRadius: Double
    public var canHitFlying: Bool
    /// 둔화량 % (0 = 둔화 없음)
    public var slowPercent: Int
    public var slowDuration: Double
    /// 신화 스킬 주기(초)·위력 (없으면 nil)
    public var skillInterval: Double?
    public var skillPower: Double?

    /// 공격 한 번의 피해
    public static func damage(_ def: UnitDef, grade: Int, rules: GameRules, damageMultiplier: Double = 1) -> Double {
        def.damage * rules.gradeDamageMultiplier[gradeIndex(grade, rules)] * damageMultiplier
    }

    /// 공격 속도 배율 (등급 × 강화 × 아군 버프)
    public static func speedMultiplier(grade: Int, rules: GameRules, speedMultiplier: Double = 1, buff: Double = 1) -> Double {
        rules.gradeSpeedMultiplier[gradeIndex(grade, rules)] * speedMultiplier * buff
    }

    public static func compute(_ def: UnitDef, grade: Int, rules: GameRules,
                               damageMultiplier: Double = 1, speedMultiplier: Double = 1) -> UnitStats {
        let damage = damage(def, grade: grade, rules: rules, damageMultiplier: damageMultiplier)
        let speed = Self.speedMultiplier(grade: grade, rules: rules, speedMultiplier: speedMultiplier)
        let perSecond = speed / def.attackInterval
        return UnitStats(damage: damage, attacksPerSecond: perSecond, dps: damage * perSecond,
                         range: def.range,
                         splashRadius: def.splashRadius * (def.activeTrait(grade: grade)?.kind == .wideSplash
                                                           ? def.activeTrait(grade: grade)!.value : 1), canHitFlying: def.canHitFlying,
                         slowPercent: def.slowFactor < 1 ? Int(((1 - def.slowFactor) * 100).rounded()) : 0,
                         slowDuration: def.slowDuration, skillInterval: def.skillInterval, skillPower: def.skillPower)
    }

    private static func gradeIndex(_ grade: Int, _ rules: GameRules) -> Int {
        min(max(grade, 1), rules.gradeDamageMultiplier.count) - 1
    }
}
