/// 슬롯 결과로 소환되는 것
public enum Summon: Equatable, Sendable {
    /// 특정 유닛 · 등급
    case unit(id: String, grade: Int)
    /// 해금된 신화 중 하나 (없으면 최고 일반 등급 랜덤)
    case randomMythic
    /// 일반 유닛 중 랜덤 · 등급
    case randomBase(grade: Int)
}

public enum MatchKind: String, Sendable {
    case triple, pair, none
}

public struct SlotOutcome: Equatable, Sendable {
    /// 릴에 실제로 멈춘 심볼 (WILD 포함)
    public var reels: [String]
    /// WILD 를 대체한 뒤의 심볼
    public var resolved: [String]
    public var summons: [Summon]
    public var gold: Int
    public var match: MatchKind
    public var jackpot: Bool
    /// 천장으로 확정된 결과인지
    public var fromPity: Bool

    public var isTriple: Bool { match == .triple }

    public init(reels: [String], resolved: [String], summons: [Summon], gold: Int, match: MatchKind,
                jackpot: Bool, fromPity: Bool) {
        self.reels = reels
        self.resolved = resolved
        self.summons = summons
        self.gold = gold
        self.match = match
        self.jackpot = jackpot
        self.fromPity = fromPity
    }
}

/// 릴 3개의 심볼을 보상으로 바꾼다. WILD 는 가장 유리한 조합으로 자동 판정한다.
public struct PayoutResolver: Sendable {
    public let data: GameData
    /// 🪙 하나당 골드 (슬롯 강화 반영)
    public var coinGold: Int
    public var coinTripleGold: Int

    public init(data: GameData, coinBonus: Int = 0) {
        self.data = data
        coinGold = data.rules.coinGold + coinBonus
        coinTripleGold = data.rules.coinTripleGold + coinBonus * 3
    }

    /// - Parameter candidates: WILD 가 대신할 수 있는 심볼 id (해금·봉인 반영)
    public func resolve(reels: [String], candidates: [String]) -> SlotOutcome {
        precondition(reels.count == 3)
        let wildIndices = reels.indices.filter { data.symbol(reels[$0])?.kind == .wild }
        let options = candidates.filter { data.symbol($0)?.kind != .wild }
        var best: SlotOutcome?
        var bestValue = -Double.infinity

        func search(_ index: Int, _ current: [String]) {
            if index == wildIndices.count {
                var outcome = evaluate(current)
                outcome.reels = reels
                let value = self.value(of: outcome)
                if value > bestValue + 1e-9 {
                    bestValue = value
                    best = outcome
                }
                return
            }
            for option in options {
                var next = current
                next[wildIndices[index]] = option
                search(index + 1, next)
            }
        }

        if wildIndices.isEmpty || options.isEmpty {
            var outcome = evaluate(reels)
            outcome.reels = reels
            return outcome
        }
        search(0, reels)
        return best!
    }

    /// 보상의 가치. WILD 판정에서 비교에 쓴다 (등급이 하나 오르면 3배).
    public func value(of outcome: SlotOutcome) -> Double {
        var total = Double(outcome.gold) / 40.0
        for summon in outcome.summons {
            switch summon {
            case .unit(_, let grade), .randomBase(let grade):
                total += pow3(grade - 1)
            case .randomMythic:
                total += pow3(data.rules.maxGrade - 1) * 1.5
            }
        }
        return total
    }

    private func pow3(_ n: Int) -> Double {
        var result = 1.0
        for _ in 0..<max(0, n) { result *= 3 }
        return result
    }

    private func kind(_ id: String) -> SymbolKind {
        data.symbol(id)?.kind ?? .coin
    }

    private func unitSummon(_ symbolId: String, grade: Int) -> Summon? {
        guard let symbol = data.symbol(symbolId), symbol.kind == .unit, let unitId = symbol.unitId else { return nil }
        return .unit(id: unitId, grade: grade)
    }

    /// WILD 가 없는 3개 심볼 판정
    func evaluate(_ symbols: [String]) -> SlotOutcome {
        var outcome = SlotOutcome(reels: symbols, resolved: symbols, summons: [], gold: 0,
                                  match: .none, jackpot: false, fromPity: false)
        var counts: [String: Int] = [:]
        for symbol in symbols { counts[symbol, default: 0] += 1 }

        if let (symbol, _) = counts.first(where: { $0.value == 3 }) {
            outcome.match = .triple
            switch kind(symbol) {
            case .unit: outcome.summons = [unitSummon(symbol, grade: 2)!]
            case .coin: outcome.gold = coinTripleGold
            case .seven:
                outcome.summons = [.randomMythic]
                outcome.jackpot = true
            case .wild: break
            }
            return outcome
        }

        if let (pair, _) = counts.first(where: { $0.value == 2 }) {
            outcome.match = .pair
            let rest = symbols.first { $0 != pair }!
            switch kind(pair) {
            case .unit:
                outcome.summons.append(unitSummon(pair, grade: 1)!)
                if kind(rest) == .coin { outcome.gold += coinGold }
            case .coin:
                outcome.gold += coinGold * 2
                if let summon = unitSummon(rest, grade: 1) { outcome.summons.append(summon) }
            case .seven:
                outcome.summons.append(.randomBase(grade: data.rules.sevenPairGrade))
                if kind(rest) == .coin { outcome.gold += coinGold }
            case .wild: break
            }
            return outcome
        }

        // 전부 다름: 가운데 릴 유닛 (가운데가 유닛이 아니면 왼쪽부터 첫 유닛)
        let order = [1, 0, 2]
        if let index = order.first(where: { kind(symbols[$0]) == .unit }) {
            outcome.summons.append(unitSummon(symbols[index], grade: 1)!)
        }
        outcome.gold += symbols.filter { kind($0) == .coin }.count * coinGold
        return outcome
    }
}
