import Foundation

// MARK: - 업적 (achievements.json) — Game Center 업적과 1:1

public enum AchievementMetric: String, Codable, Sendable, CaseIterable {
    case stagesCleared, chaptersCleared, totalStars, mythicsUnlocked, endlessBestWave
    case spins, kills, jackpots, merges, victories
    case goldGoblins, fevers, bestCombo, checkInDays
    case enemiesDiscovered, skinsOwned, eventBestWave
    case bossRushBest, awakenings
}

public struct AchievementDef: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var nameKo: String
    public var nameEn: String
    public var descKo: String
    public var descEn: String
    public var metric: AchievementMetric
    public var target: Int
    /// Game Center 포인트 (합계 1000 이하)
    public var points: Int
    /// 배지에 쓸 그림 이름 (Assets 의 Art)
    public var icon: String
}

// MARK: - 주간 이벤트 (events.json)

public struct EventMilestone: Codable, Sendable, Equatable {
    public var wave: Int
    public var gems: Int
    /// 한정 이벤트 보상 스킨 (skins.json 의 eventOnly 스킨)
    public var skin: String? = nil
}

public struct EventDef: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var nameKo: String
    public var nameEn: String
    public var descKo: String
    public var descEn: String
    public var icon: String
    /// 심볼 등장 가중치 덮어쓰기 (심볼 id → 가중치)
    public var symbolWeights: [String: Double]
    public var enemyHp: Double
    public var enemySpeed: Double
    public var gold: Double
    public var startGold: Int
    public var blessingChoices: Int
    /// 등장 적 구성 (적 id → 가중치)
    public var composition: [String: Double]
    public var milestones: [EventMilestone]
    /// 기간 한정 이벤트: 이 주 번호들에는 순환 대신 이 이벤트가 열린다 (예: 설날)
    public var weeks: [Int]? = nil

    public var isLimited: Bool { weeks != nil }
}

public struct EventTable: Codable, Sendable, Equatable {
    public var params: EndlessParams
    public var gemsPerWave: Double
    public var events: [EventDef]

    public init(params: EndlessParams, gemsPerWave: Double, events: [EventDef]) {
        self.params = params
        self.gemsPerWave = gemsPerWave
        self.events = events
    }

    /// 이번 주 번호 (2026-12-28 월요일 = 0 주차, 월요일 0시 기준, 기기 현지 시간)
    public static func weekIndex(for date: Date, calendar: Calendar = .current) -> Int {
        var components = DateComponents()
        components.year = 2026; components.month = 12; components.day = 28
        guard let origin = calendar.date(from: components) else { return 0 }
        let start = calendar.startOfDay(for: origin)
        let days = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0
        return days >= 0 ? days / 7 : (days - 6) / 7
    }

    /// 주 번호 → 이벤트. 기간 한정 이벤트가 있으면 그것, 아니면 일반 이벤트 순환
    public func event(week: Int) -> EventDef? {
        if let limited = events.first(where: { $0.weeks?.contains(week) == true }) { return limited }
        let regular = events.filter { !$0.isLimited }
        guard !regular.isEmpty else { return nil }
        let count = regular.count
        return regular[((week % count) + count) % count]
    }

    /// 주 번호의 시작 시각 (월요일 0시)
    public static func weekStart(_ week: Int, calendar: Calendar = .current) -> Date {
        var components = DateComponents()
        components.year = 2026; components.month = 12; components.day = 28
        let origin = calendar.startOfDay(for: calendar.date(from: components) ?? Date())
        return calendar.date(byAdding: .day, value: week * 7, to: origin) ?? origin
    }

    /// 한정 이벤트가 끝나는 시각 (마지막 주 다음 월요일 0시). 일반 이벤트는 다음 주 시작
    public func endDate(of event: EventDef, after date: Date, calendar: Calendar = .current) -> Date {
        if let last = event.weeks?.max() { return Self.weekStart(last + 1, calendar: calendar) }
        return Self.nextWeekStart(after: date, calendar: calendar)
    }

    /// 다음 주 이벤트가 시작되는 시각 (다음 월요일 0시)
    public static func nextWeekStart(after date: Date, calendar: Calendar = .current) -> Date {
        let week = weekIndex(for: date, calendar: calendar)
        var components = DateComponents()
        components.year = 2026; components.month = 12; components.day = 28
        let origin = calendar.startOfDay(for: calendar.date(from: components) ?? date)
        return calendar.date(byAdding: .day, value: (week + 1) * 7, to: origin) ?? date
    }
}

// MARK: - 스킨 (skins.json) — 보석으로만 산다 (현금 판매 없음)

public struct SkinDef: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var unitId: String
    public var nameKo: String
    public var nameEn: String
    public var price: Int
    /// 한정 이벤트 보상으로만 얻는다 (팔지 않음)
    public var eventOnly: Bool? = nil

    public var isEventOnly: Bool { eventOnly == true }
    /// 스킨 팩(현금 인앱결제, 꾸미기 전용) 상품 ID. 있으면 보석으로 살 수 없다
    public var pack: String? = nil
}

// MARK: - 리뷰 요청·알림 규칙 (features.json)

public struct ReviewRules: Codable, Sendable, Equatable {
    /// 이만큼 이긴 뒤부터 묻는다
    public var minVictories: Int
    /// 한 번 물은 뒤 다시 묻기까지 최소 날 수
    public var cooldownDays: Int
    /// 평생 최대 횟수 (애플도 1년 3회로 제한)
    public var maxPrompts: Int

    public init(minVictories: Int, cooldownDays: Int, maxPrompts: Int) {
        self.minVictories = minVictories
        self.cooldownDays = cooldownDays
        self.maxPrompts = maxPrompts
    }
}

public struct NotificationRules: Codable, Sendable, Equatable {
    /// 알림 보내는 시각 (현지 시간, 시)
    public var hour: Int
    /// 마지막 접속 후 n 일 뒤 복귀 알림
    public var comebackDays: [Int]
    /// 새 주간 이벤트 알림 시각 (월요일, 시)
    public var weeklyEventHour: Int

    public init(hour: Int, comebackDays: [Int], weeklyEventHour: Int) {
        self.hour = hour
        self.comebackDays = comebackDays
        self.weeklyEventHour = weeklyEventHour
    }
}

/// 날짜 번호 yyyyMMdd → 1970-01-01 부터의 날 수 (날 차이 계산용)
public func dayOrdinal(_ day: Int) -> Int {
    let y = day / 10000, m = day / 100 % 100, d = day % 100
    // 그레고리력 일수 (Howard Hinnant 알고리즘)
    let yy = m <= 2 ? y - 1 : y
    let era = (yy >= 0 ? yy : yy - 399) / 400
    let yoe = yy - era * 400
    let mp = (m + 9) % 12
    let doy = (153 * mp + 2) / 5 + d - 1
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
    return era * 146097 + doe - 719468
}
