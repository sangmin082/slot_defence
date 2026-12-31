import Foundation

// 업적 · 리뷰 요청 · 알림 일정 · 주간 이벤트 · 스킨 · 도감

public enum SkinError: Error, Equatable, Sendable {
    case unknown, owned, notEnoughGems, notOwned, eventOnly, inPack
}

/// 기기에서 예약할 알림 하나
public struct PlannedNotification: Equatable, Sendable {
    public enum Kind: String, Sendable {
        case checkIn, comeback, weeklyEvent
    }
    public var id: String
    public var kind: Kind
    public var date: Date
    /// comeback 은 접속하지 않은 날 수, checkIn 은 받을 보석
    public var value: Int
}

extension Progression {
    // MARK: - 업적

    public func achievementValue(_ metric: AchievementMetric) -> Int {
        let totals = save.totals
        switch metric {
        case .stagesCleared: return save.stars.values.filter { $0 > 0 }.count
        case .chaptersCleared: return (1...data.chapterCount).filter { isChapterCleared($0) }.count
        case .totalStars: return totalStars
        case .mythicsUnlocked: return unlockedMythics.count
        case .endlessBestWave: return save.endlessBestWave
        case .spins: return totals.spins
        case .kills: return totals.kills
        case .jackpots: return totals.jackpots
        case .merges: return totals.merges
        case .victories: return totals.victories
        case .goldGoblins: return totals.goldGoblins
        case .fevers: return totals.fevers
        case .bestCombo: return totals.bestCombo
        case .checkInDays: return save.checkIn.claimed
        case .enemiesDiscovered: return discoveredEnemies.count
        case .skinsOwned: return save.ownedSkins.count
        case .eventBestWave: return save.eventBestWave
        case .bossRushBest: return save.bossRushBest
        case .awakenings: return save.awakenings.values.reduce(0, +)
        }
    }

    /// 0...1
    public func achievementProgress(_ def: AchievementDef) -> Double {
        guard def.target > 0 else { return 1 }
        return min(1, Double(achievementValue(def.metric)) / Double(def.target))
    }

    /// 새로 달성한 업적을 기록하고 돌려준다 (토스트·Game Center 보고용)
    public mutating func collectNewAchievements() -> [AchievementDef] {
        let done = Set(save.achievements)
        let fresh = data.achievements.filter { !done.contains($0.id) && achievementProgress($0) >= 1 }
        save.achievements += fresh.map(\.id)
        return fresh
    }

    // MARK: - 별점 리뷰 요청

    /// 기분 좋은 순간(첫 보스 클리어·새 최고 기록)에만, 충분히 플레이한 뒤, 드물게 묻는다
    public func shouldRequestReview(day: Int, reward: RewardSummary, bossStage: Bool) -> Bool {
        let rules = data.features.review
        guard save.totals.victories >= rules.minVictories, save.review.count < rules.maxPrompts else { return false }
        if save.review.count > 0, dayOrdinal(day) - dayOrdinal(save.review.lastDay) < rules.cooldownDays { return false }
        return (reward.firstClear && bossStage) || reward.newBest || reward.chapterUnlocked != nil
    }

    public mutating func markReviewRequested(day: Int) {
        save.review.lastDay = day
        save.review.count += 1
    }

    // MARK: - 알림 일정

    /// 앱을 떠날 때 다시 예약할 알림들. now 이후 것만.
    public func plannedNotifications(now: Date, calendar: Calendar = .current) -> [PlannedNotification] {
        let rules = data.features.notifications
        var result: [PlannedNotification] = []
        func at(_ date: Date, hour: Int) -> Date? {
            calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date)
        }
        let today = Self.dayKey(now, calendar: calendar)
        // 출석 보상: 오늘 안 받았고 아직 저녁 전이면 오늘, 아니면 내일 저녁
        let gems = data.features.checkIn.gems
        if !gems.isEmpty, let todayAt = at(now, hour: rules.hour) {
            let claimedToday = save.checkIn.lastDay == today
            let next = (!claimedToday && todayAt > now) ? todayAt
                : calendar.date(byAdding: .day, value: 1, to: todayAt) ?? todayAt
            let index = save.checkIn.claimed % gems.count
            result.append(PlannedNotification(id: "checkIn", kind: .checkIn, date: next, value: gems[index]))
        }
        // 복귀 알림
        for days in rules.comebackDays where days > 0 {
            if let base = calendar.date(byAdding: .day, value: days, to: now), let date = at(base, hour: rules.hour) {
                result.append(PlannedNotification(id: "comeback\(days)", kind: .comeback, date: date, value: days))
            }
        }
        // 새 주간 이벤트 (이벤트 모드가 열린 뒤에만)
        if !data.events.events.isEmpty, isEventUnlocked {
            let start = EventTable.nextWeekStart(after: now, calendar: calendar)
            if let date = at(start, hour: rules.weeklyEventHour) {
                result.append(PlannedNotification(id: "weeklyEvent", kind: .weeklyEvent, date: date, value: 0))
            }
        }
        return result.filter { $0.date > now }.sorted { $0.date < $1.date }
    }

    /// 날짜 → yyyyMMdd
    public static func dayKey(_ date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return (parts.year ?? 2026) * 10000 + (parts.month ?? 1) * 100 + (parts.day ?? 1)
    }

    // MARK: - 주간 이벤트

    /// 챕터 1 을 깨면 열린다
    public var isEventUnlocked: Bool { isChapterCleared(1) }

    public func currentEvent(week: Int) -> EventDef? { data.events.event(week: week) }

    /// 이번 주 기록 (주가 바뀌었으면 빈 기록)
    public func weeklyState(week: Int) -> WeeklyEventState {
        save.weekly.week == week ? save.weekly : WeeklyEventState()
    }

    /// 이벤트 규칙을 전투 보정치에 얹는다
    public func applyEvent(_ event: EventDef, to modifiers: inout BattleModifiers) {
        modifiers.enemyHpMultiplier *= event.enemyHp
        modifiers.enemySpeedMultiplier *= event.enemySpeed
        modifiers.goldMultiplier *= event.gold
        modifiers.startGoldBonus += event.startGold
        for (id, weight) in event.symbolWeights { modifiers.symbolWeights[id] = weight }
        modifiers.blessingChoices = event.blessingChoices
    }

    public mutating func recordEvent(week: Int, stats: BattleStats) -> RewardSummary {
        var reward = RewardSummary()
        recordTotals(stats, victory: false)
        if save.weekly.week != week {
            save.weekly = WeeklyEventState()
            save.weekly.week = week
        }
        let wave = stats.wavesCleared
        reward.gems = Int(Double(wave) * data.events.gemsPerWave)
        if wave > save.weekly.bestWave {
            save.weekly.bestWave = wave
            reward.newBest = true
        }
        save.eventBestWave = max(save.eventBestWave, wave)
        if let event = data.events.event(week: week) {
            for milestone in event.milestones where wave >= milestone.wave && !save.weekly.claimed.contains(milestone.wave) {
                save.weekly.claimed.append(milestone.wave)
                reward.gems += milestone.gems
                reward.eventMilestones.append(milestone.wave)
                if let skin = milestone.skin, !save.ownedSkins.contains(skin) {
                    save.ownedSkins.append(skin)
                    reward.eventSkins.append(skin)
                }
            }
        }
        save.gems += reward.gems
        return reward
    }

    // MARK: - 스킨

    public func ownsSkin(_ id: String) -> Bool { save.ownedSkins.contains(id) }

    public func equippedSkin(for unitId: String) -> SkinDef? {
        save.equippedSkins[unitId].flatMap { data.skin($0) }
    }

    public mutating func buySkin(_ id: String) throws {
        guard let skin = data.skin(id) else { throw SkinError.unknown }
        guard !ownsSkin(id) else { throw SkinError.owned }
        guard !skin.isEventOnly else { throw SkinError.eventOnly }
        guard skin.pack == nil else { throw SkinError.inPack }
        guard save.gems >= skin.price else { throw SkinError.notEnoughGems }
        save.gems -= skin.price
        save.ownedSkins.append(id)
        save.equippedSkins[skin.unitId] = id
        addMission(.gemsSpent, skin.price)
    }

    /// 스킨 팩 상품의 스킨들
    public func skins(inPack productId: String) -> [SkinDef] { data.skins.filter { $0.pack == productId } }

    /// 스킨 팩 구매·복원(owned) 또는 환불(!owned)을 반영한다. 바뀌었으면 true
    @discardableResult
    public mutating func setPack(_ productId: String, owned: Bool) -> Bool {
        let ids = skins(inPack: productId).map(\.id)
        let before = save.ownedSkins
        if owned {
            for id in ids where !save.ownedSkins.contains(id) { save.ownedSkins.append(id) }
        } else {
            save.ownedSkins.removeAll { ids.contains($0) }
            save.equippedSkins = save.equippedSkins.filter { !ids.contains($0.value) }
        }
        return save.ownedSkins != before
    }

    /// nil 이면 기본 모습으로
    public mutating func equipSkin(_ id: String?, unitId: String) throws {
        guard let id else {
            save.equippedSkins[unitId] = nil
            return
        }
        guard let skin = data.skin(id), skin.unitId == unitId else { throw SkinError.unknown }
        guard ownsSkin(id) else { throw SkinError.notOwned }
        save.equippedSkins[unitId] = id
    }

    // MARK: - 도감

    /// 한 번이라도 처치한 적
    public var discoveredEnemies: Set<String> {
        Set(save.codex.enemyKills.filter { $0.value > 0 }.map(\.key))
    }

    /// 한 번이라도 필드에 나온 유닛 (기본 유닛은 처음부터 공개)
    public func isUnitDiscovered(_ unitId: String) -> Bool {
        guard let def = data.unit(unitId) else { return false }
        return !def.mythic || (save.codex.unitBestGrade[unitId] ?? 0) > 0
    }
}
