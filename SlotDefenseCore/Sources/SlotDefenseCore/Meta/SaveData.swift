import Foundation

public struct Settings: Codable, Equatable, Sendable {
    public var sound = true
    public var music = true
    public var haptics = true
    public var battleSpeed = 1.0
    public var notifications = true

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sound = try c.decodeIfPresent(Bool.self, forKey: .sound) ?? true
        music = try c.decodeIfPresent(Bool.self, forKey: .music) ?? true
        haptics = try c.decodeIfPresent(Bool.self, forKey: .haptics) ?? true
        battleSpeed = try c.decodeIfPresent(Double.self, forKey: .battleSpeed) ?? 1
        notifications = try c.decodeIfPresent(Bool.self, forKey: .notifications) ?? true
    }
}

/// 하루 단위 횟수 (날짜가 바뀌면 0 으로)
public struct DailyCounter: Codable, Equatable, Sendable {
    public var day = 0
    public var count = 0

    public init() {}

    public func value(on day: Int) -> Int { self.day == day ? count : 0 }

    public mutating func add(on day: Int, _ amount: Int = 1) {
        if self.day != day {
            self.day = day
            count = 0
        }
        count += amount
    }
}

public struct MissionProgress: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var progress: Int
    public var claimed: Bool

    public init(id: String, progress: Int = 0, claimed: Bool = false) {
        self.id = id
        self.progress = progress
        self.claimed = claimed
    }
}

public struct MissionState: Codable, Equatable, Sendable {
    public var day = 0
    public var entries: [MissionProgress] = []

    public init() {}
}

public struct DailyChallengeState: Codable, Equatable, Sendable {
    public var day = 0
    public var attempts = 0
    public var extraUnlocked = false
    public var bestWave = 0

    public init() {}
}

public struct LifetimeStats: Codable, Equatable, Sendable {
    public var spins = 0
    public var kills = 0
    public var jackpots = 0
    public var merges = 0
    public var battles = 0
    public var victories = 0
    public var goldGoblins = 0
    public var fevers = 0
    public var bestCombo = 0
    public var blessings = 0

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        spins = try c.decodeIfPresent(Int.self, forKey: .spins) ?? 0
        kills = try c.decodeIfPresent(Int.self, forKey: .kills) ?? 0
        jackpots = try c.decodeIfPresent(Int.self, forKey: .jackpots) ?? 0
        merges = try c.decodeIfPresent(Int.self, forKey: .merges) ?? 0
        battles = try c.decodeIfPresent(Int.self, forKey: .battles) ?? 0
        victories = try c.decodeIfPresent(Int.self, forKey: .victories) ?? 0
        goldGoblins = try c.decodeIfPresent(Int.self, forKey: .goldGoblins) ?? 0
        fevers = try c.decodeIfPresent(Int.self, forKey: .fevers) ?? 0
        bestCombo = try c.decodeIfPresent(Int.self, forKey: .bestCombo) ?? 0
        blessings = try c.decodeIfPresent(Int.self, forKey: .blessings) ?? 0
    }
}

/// 출석 보상
public struct CheckInState: Codable, Equatable, Sendable {
    /// 마지막으로 받은 날 (날짜 번호)
    public var lastDay = 0
    /// 지금까지 받은 날 수
    public var claimed = 0

    public init() {}
}

/// 도감: 처치한 적 종류별 수, 유닛별 최고 등급
public struct CodexState: Codable, Equatable, Sendable {
    public var enemyKills: [String: Int] = [:]
    public var unitBestGrade: [String: Int] = [:]

    public init() {}
}

/// 별점 리뷰 요청 기록
public struct ReviewState: Codable, Equatable, Sendable {
    public var lastDay = 0
    public var count = 0

    public init() {}
}

/// 이번 주 이벤트 기록
public struct WeeklyEventState: Codable, Equatable, Sendable {
    public var week = Int.min
    public var bestWave = 0
    /// 이번 주에 받은 마일스톤 웨이브
    public var claimed: [Int] = []

    public init() {}
}

/// 저장 데이터. 키가 빠져 있어도(이전 버전) 기본값으로 읽는다.
public struct SaveData: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var version = SaveData.currentVersion
    public var gems = 0
    /// "챕터-스테이지" → 별 (0~3)
    public var stars: [String: Int] = [:]
    public var unitLevels: [String: Int] = [:]
    public var slotLevels: [String: Int] = [:]
    public var tutorialDone = false
    public var attPrompted = false
    public var settings = Settings()
    public var endlessBestWave = 0
    public var daily = DailyChallengeState()
    public var missions = MissionState()
    public var freeGemAds = DailyCounter()
    /// 광고 제거 구매자가 오늘 광고 없이 받은 무료 스핀
    public var adFreeSpins = DailyCounter()
    public var totals = LifetimeStats()
    /// StoreKit 결과 캐시 (오프라인에서도 광고를 숨기기 위해)
    public var adsRemoved = false
    public var lastPlayedChapter = 1
    public var checkIn = CheckInState()
    public var codex = CodexState()
    public var ownedSkins: [String] = []
    /// 유닛 id → 장착한 스킨 id
    public var equippedSkins: [String: String] = [:]
    /// 달성한 업적 id
    public var achievements: [String] = []
    public var review = ReviewState()
    public var weekly = WeeklyEventState()
    public var eventBestWave = 0
    /// 마지막으로 바꾼 시각 (1970 기준 초). iCloud 병합 때 어느 쪽이 최신인지 본다
    public var modifiedAt: Double = 0
    /// 진행 상황을 초기화할 때마다 1씩 오른다. 병합할 때 더 큰 쪽만 살린다 (초기화가 되살아나지 않게)
    public var resetGeneration = 0
    /// 유닛 각성 단계 (최대 레벨 이후)
    public var awakenings: [String: Int] = [:]
    /// 보스 러시 최고 기록 (쓰러뜨린 보스 수)
    public var bossRushBest = 0

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        gems = try c.decodeIfPresent(Int.self, forKey: .gems) ?? 0
        stars = try c.decodeIfPresent([String: Int].self, forKey: .stars) ?? [:]
        unitLevels = try c.decodeIfPresent([String: Int].self, forKey: .unitLevels) ?? [:]
        slotLevels = try c.decodeIfPresent([String: Int].self, forKey: .slotLevels) ?? [:]
        tutorialDone = try c.decodeIfPresent(Bool.self, forKey: .tutorialDone) ?? false
        attPrompted = try c.decodeIfPresent(Bool.self, forKey: .attPrompted) ?? false
        settings = try c.decodeIfPresent(Settings.self, forKey: .settings) ?? Settings()
        endlessBestWave = try c.decodeIfPresent(Int.self, forKey: .endlessBestWave) ?? 0
        daily = try c.decodeIfPresent(DailyChallengeState.self, forKey: .daily) ?? DailyChallengeState()
        missions = try c.decodeIfPresent(MissionState.self, forKey: .missions) ?? MissionState()
        freeGemAds = try c.decodeIfPresent(DailyCounter.self, forKey: .freeGemAds) ?? DailyCounter()
        adFreeSpins = try c.decodeIfPresent(DailyCounter.self, forKey: .adFreeSpins) ?? DailyCounter()
        totals = try c.decodeIfPresent(LifetimeStats.self, forKey: .totals) ?? LifetimeStats()
        adsRemoved = try c.decodeIfPresent(Bool.self, forKey: .adsRemoved) ?? false
        lastPlayedChapter = try c.decodeIfPresent(Int.self, forKey: .lastPlayedChapter) ?? 1
        checkIn = try c.decodeIfPresent(CheckInState.self, forKey: .checkIn) ?? CheckInState()
        codex = try c.decodeIfPresent(CodexState.self, forKey: .codex) ?? CodexState()
        ownedSkins = try c.decodeIfPresent([String].self, forKey: .ownedSkins) ?? []
        equippedSkins = try c.decodeIfPresent([String: String].self, forKey: .equippedSkins) ?? [:]
        achievements = try c.decodeIfPresent([String].self, forKey: .achievements) ?? []
        review = try c.decodeIfPresent(ReviewState.self, forKey: .review) ?? ReviewState()
        weekly = try c.decodeIfPresent(WeeklyEventState.self, forKey: .weekly) ?? WeeklyEventState()
        eventBestWave = try c.decodeIfPresent(Int.self, forKey: .eventBestWave) ?? 0
        modifiedAt = try c.decodeIfPresent(Double.self, forKey: .modifiedAt) ?? 0
        resetGeneration = try c.decodeIfPresent(Int.self, forKey: .resetGeneration) ?? 0
        awakenings = try c.decodeIfPresent([String: Int].self, forKey: .awakenings) ?? [:]
        bossRushBest = try c.decodeIfPresent(Int.self, forKey: .bossRushBest) ?? 0
        // 이후 버전에서 구조가 바뀌면 여기서 version 을 보고 옮긴다
        version = SaveData.currentVersion
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }

    public static func decode(_ data: Data) throws -> SaveData {
        try JSONDecoder().decode(SaveData.self, from: data)
    }
}
