import Foundation

public struct Settings: Codable, Equatable, Sendable {
    public var sound = true
    public var music = true
    public var haptics = true
    public var battleSpeed = 1.0

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sound = try c.decodeIfPresent(Bool.self, forKey: .sound) ?? true
        music = try c.decodeIfPresent(Bool.self, forKey: .music) ?? true
        haptics = try c.decodeIfPresent(Bool.self, forKey: .haptics) ?? true
        battleSpeed = try c.decodeIfPresent(Double.self, forKey: .battleSpeed) ?? 1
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

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        spins = try c.decodeIfPresent(Int.self, forKey: .spins) ?? 0
        kills = try c.decodeIfPresent(Int.self, forKey: .kills) ?? 0
        jackpots = try c.decodeIfPresent(Int.self, forKey: .jackpots) ?? 0
        merges = try c.decodeIfPresent(Int.self, forKey: .merges) ?? 0
        battles = try c.decodeIfPresent(Int.self, forKey: .battles) ?? 0
        victories = try c.decodeIfPresent(Int.self, forKey: .victories) ?? 0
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
