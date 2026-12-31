import Foundation

/// 두 기기(또는 iCloud 와 이 기기)의 저장 데이터를 합친다.
///
/// - 기준: 전투를 더 많이 한 쪽, 같으면 더 최근에 바꾼 쪽. 보석·설정·오늘 미션처럼
///   "현재 값"인 것은 기준 쪽을 그대로 쓴다.
/// - 줄어들지 않는 진행(별, 강화 레벨, 최고 기록, 누적 통계, 도감, 업적, 스킨, 구매)은
///   양쪽 중 큰 값·합집합을 쓴다. 그래서 어느 기기에서 무엇을 해도 진행이 사라지지 않는다.
extension SaveData {
    public func merged(with other: SaveData) -> SaveData {
        if resetGeneration != other.resetGeneration {
            return resetGeneration > other.resetGeneration ? self : other
        }
        let selfFirst = (totals.battles, modifiedAt) >= (other.totals.battles, other.modifiedAt)
        var base = selfFirst ? self : other
        let rest = selfFirst ? other : self

        base.stars = base.stars.merging(rest.stars, uniquingKeysWith: max)
        base.unitLevels = base.unitLevels.merging(rest.unitLevels, uniquingKeysWith: max)
        base.slotLevels = base.slotLevels.merging(rest.slotLevels, uniquingKeysWith: max)
        base.tutorialDone = base.tutorialDone || rest.tutorialDone
        base.attPrompted = base.attPrompted || rest.attPrompted
        base.endlessBestWave = max(base.endlessBestWave, rest.endlessBestWave)
        base.eventBestWave = max(base.eventBestWave, rest.eventBestWave)
        base.awakenings = base.awakenings.merging(rest.awakenings, uniquingKeysWith: max)
        base.bossRushBest = max(base.bossRushBest, rest.bossRushBest)
        base.adsRemoved = base.adsRemoved || rest.adsRemoved
        base.totals = base.totals.merged(with: rest.totals)
        base.codex.enemyKills = base.codex.enemyKills.merging(rest.codex.enemyKills, uniquingKeysWith: max)
        base.codex.unitBestGrade = base.codex.unitBestGrade.merging(rest.codex.unitBestGrade, uniquingKeysWith: max)
        base.ownedSkins = union(base.ownedSkins, rest.ownedSkins)
        base.achievements = union(base.achievements, rest.achievements)
        base.equippedSkins = base.equippedSkins.filter { base.ownedSkins.contains($0.value) }

        // 출석: 더 많이 받은 쪽 (같은 날 두 번 받지 않게 마지막 날도 큰 쪽)
        if (rest.checkIn.claimed, rest.checkIn.lastDay) > (base.checkIn.claimed, base.checkIn.lastDay) {
            base.checkIn = rest.checkIn
        }
        base.review.count = max(base.review.count, rest.review.count)
        base.review.lastDay = max(base.review.lastDay, rest.review.lastDay)

        // 같은 날의 데일리 도전·같은 주의 이벤트는 횟수·보상 기록을 합친다
        if base.daily.day == rest.daily.day {
            base.daily.attempts = max(base.daily.attempts, rest.daily.attempts)
            base.daily.extraUnlocked = base.daily.extraUnlocked || rest.daily.extraUnlocked
            base.daily.bestWave = max(base.daily.bestWave, rest.daily.bestWave)
        } else if rest.daily.day > base.daily.day {
            base.daily = rest.daily
        }
        if base.weekly.week == rest.weekly.week {
            base.weekly.bestWave = max(base.weekly.bestWave, rest.weekly.bestWave)
            base.weekly.claimed = union(base.weekly.claimed, rest.weekly.claimed).sorted()
        } else if rest.weekly.week > base.weekly.week {
            base.weekly = rest.weekly
        }
        base.modifiedAt = max(base.modifiedAt, rest.modifiedAt)
        return base
    }

    /// 아무것도 하지 않은 새 저장인지 (새 기기 첫 실행)
    public var isFresh: Bool {
        totals.battles == 0 && stars.isEmpty && gems == 0 && !adsRemoved
    }
}

private func union<T: Hashable>(_ a: [T], _ b: [T]) -> [T] {
    var seen = Set(a)
    return a + b.filter { seen.insert($0).inserted }
}

extension LifetimeStats {
    func merged(with other: LifetimeStats) -> LifetimeStats {
        var result = self
        result.spins = max(spins, other.spins)
        result.kills = max(kills, other.kills)
        result.jackpots = max(jackpots, other.jackpots)
        result.merges = max(merges, other.merges)
        result.battles = max(battles, other.battles)
        result.victories = max(victories, other.victories)
        result.goldGoblins = max(goldGoblins, other.goldGoblins)
        result.fevers = max(fevers, other.fevers)
        result.bestCombo = max(bestCombo, other.bestCombo)
        result.blessings = max(blessings, other.blessings)
        return result
    }
}
