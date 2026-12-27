/// 천장(pity): 정해진 횟수 연속으로 3개 일치를 못 하면 다음 스핀이 3개 일치로 확정된다.
public struct PityCounter: Sendable, Equatable {
    public var threshold: Int
    public private(set) var misses: Int = 0

    public init(threshold: Int) {
        self.threshold = max(1, threshold)
    }

    /// 다음 스핀이 확정인지
    public var isGuaranteed: Bool { misses >= threshold }
    /// HUD 게이지 0...1
    public var progress: Double { min(1, Double(misses) / Double(threshold)) }

    public mutating func record(triple: Bool) {
        misses = triple ? 0 : misses + 1
    }
}

public enum SpinError: Error, Equatable, Sendable {
    case notEnoughGold
    case gridFull
    case holdLocked
    case invalidHold
    case notRunning
}

/// 슬롯머신: 릴 3개, 비용 증가, HOLD, 천장, 심볼 해금·봉인.
///
/// 각 스핀은 (시드, 스핀 번호) 로 만든 독립 난수를 쓴다. 그래서 데일리 챌린지에서
/// n 번째 스핀의 릴은 다른 행동(합성·전투)과 상관없이 모든 기기에서 같다.
public struct SlotMachine: Sendable {
    public let data: GameData
    public let seed: UInt64
    /// 심볼 해금 기준 챕터 (무한·데일리는 전부 해금)
    public var chapter: Int
    public var resolver: PayoutResolver
    public var pity: PityCounter
    public var spinDiscount: Int
    public var holdUnlocked: Bool
    public private(set) var spinCount: Int = 0
    public private(set) var reels: [String]
    /// 현재 봉인된 심볼 (심볼 저주 웨이브)
    public var sealed: Set<String> = []
    /// 튜토리얼 등에서 정해 둔 결과 (앞에서부터 사용)
    public var scripted: [[String]] = []
    /// 심볼 등장 가중치 덮어쓰기 (주간 이벤트)
    public var weightOverrides: [String: Double] = [:]

    public init(data: GameData, seed: UInt64, chapter: Int, coinBonus: Int = 0, spinDiscount: Int = 0,
                pityReduce: Int = 0, holdUnlocked: Bool = true) {
        self.data = data
        self.seed = seed
        self.chapter = chapter
        resolver = PayoutResolver(data: data, coinBonus: coinBonus)
        pity = PityCounter(threshold: max(3, data.rules.pityThreshold - pityReduce))
        self.spinDiscount = spinDiscount
        self.holdUnlocked = holdUnlocked
        let units = data.symbols.filter { $0.kind == .unit }.map(\.id)
        reels = Array(units.prefix(3))
        if reels.count < 3 { reels = Array(repeating: data.symbols[0].id, count: 3) }
    }

    /// 지금 릴에 나올 수 있는 심볼
    public var availableSymbols: [SymbolDef] {
        data.symbols.filter { $0.unlockChapter <= chapter && !sealed.contains($0.id) }
    }

    public var spinCost: Int {
        let rules = data.rules
        let raw = min(rules.spinCostMax, rules.spinBaseCost + rules.spinCostStep * spinCount)
        return max(1, raw - spinDiscount)
    }

    public var holdCost: Int {
        Int((Double(spinCost) * data.rules.holdCostMultiplier).rounded())
    }

    /// 릴을 돌린다. 비용 지불·그리드 확인은 Battle 이 한다.
    /// - Parameter hold: 고정할 릴 번호 (0...2). nil 이면 전부 돌린다.
    public mutating func spin(hold: Int? = nil) -> SlotOutcome {
        var rng = SeededRandom.derived(seed: seed, stream: 1, index: UInt64(spinCount))
        spinCount += 1
        let available = availableSymbols
        let candidates = available.map(\.id)
        var next = reels

        if !scripted.isEmpty {
            next = scripted.removeFirst()
        } else if pity.isGuaranteed {
            // 천장: 3개 일치 확정. HOLD 한 릴은 그대로 두고 나머지를 그 심볼로 맞춘다
            // (고정한 릴이 WILD 면 랜덤 유닛으로 맞춘다).
            let unitSymbols = available.filter { $0.kind == .unit }.map(\.id)
            var pick = unitSymbols.isEmpty ? candidates[0] : unitSymbols[rng.nextInt(unitSymbols.count)]
            if let hold, data.symbol(reels[hold])?.kind != .wild {
                pick = reels[hold]
            }
            next = [pick, pick, pick]
            if let hold { next[hold] = reels[hold] }
        } else {
            let weights = available.map { weightOverrides[$0.id] ?? $0.weight }
            for index in 0..<3 where index != hold {
                next[index] = available[rng.weightedIndex(weights)].id
            }
        }
        reels = next
        var outcome = resolver.resolve(reels: next, candidates: candidates)
        outcome.fromPity = pity.isGuaranteed && outcome.isTriple
        pity.record(triple: outcome.isTriple)
        return outcome
    }
}
