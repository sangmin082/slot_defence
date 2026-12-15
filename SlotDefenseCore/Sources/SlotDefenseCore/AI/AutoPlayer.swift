/// 간단한 규칙 기반 플레이어. 밸런스 시뮬레이터와 스크린샷용 데모에서 쓴다.
/// 규칙: 합성 가능하면 즉시 합성 → 골드가 있으면 스핀 → 칸이 꽉 찼으면 가장 약한 유닛 판매.
public struct AutoPlayer: Sendable {
    /// 몇 초마다 판단할지 (사람 손 속도)
    public var thinkInterval: Double
    /// 무료 스핀(광고 보상)을 쓸지
    public var usesFreeSpins: Bool
    /// 칸이 꽉 차면 약한 유닛을 팔지
    public var sellsWhenFull: Bool
    private var timer: Double = 0

    public init(thinkInterval: Double = 0.5, usesFreeSpins: Bool = false, sellsWhenFull: Bool = true) {
        self.thinkInterval = thinkInterval
        self.usesFreeSpins = usesFreeSpins
        self.sellsWhenFull = sellsWhenFull
    }

    public mutating func update(_ battle: Battle, dt: Double) {
        timer -= dt
        guard timer <= 0, battle.status == .running else { return }
        timer = thinkInterval
        act(battle)
    }

    /// 한 번 판단: 행동 하나만 한다
    public func act(_ battle: Battle) {
        if let pick = Self.pickBlessing(battle) {
            battle.chooseBlessing(pick)
            return
        }
        if mergeOnce(battle) { return }
        if usesFreeSpins, battle.freeSpinsLeft > 0, !battle.grid.isFull {
            _ = try? battle.freeSpin()
            return
        }
        if battle.spinBlockReason() == nil {
            _ = try? battle.spin()
            return
        }
        if sellsWhenFull, battle.grid.isFull, battle.gold < battle.slot.spinCost {
            return
        }
        if sellsWhenFull, battle.grid.isFull {
            sellWeakest(battle)
        }
    }

    /// 축복 고르기: 가장 많이 가진 유닛 강화 > 전체 공격력 > 공격 속도 > 나머지
    public static func pickBlessing(_ battle: Battle) -> String? {
        let offer = battle.blessingOffer
        guard !offer.isEmpty else { return nil }
        let counts = battle.unitCounts
        func score(_ blessing: BlessingDef) -> Double {
            switch blessing.kind {
            case .unitDamage:
                let share = Double(counts[blessing.unitId ?? ""] ?? 0) / Double(max(1, counts.values.reduce(0, +)))
                return blessing.value * share * 2.2
            case .allDamage: return blessing.value * 2
            case .allSpeed: return blessing.value * 2
            case .range: return blessing.value
            case .spinDiscount: return 0.15
            case .gold: return 0.2
            case .killGold: return 0.18
            }
        }
        return offer.max { score($0) < score($1) }?.id
    }

    /// 높은 등급부터 합성
    @discardableResult
    public func mergeOnce(_ battle: Battle) -> Bool {
        let rules = battle.mergeRules
        let candidates = battle.grid.units
            .filter { rules.canMerge($0.cell, in: battle.grid) }
            .sorted { $0.unit.grade > $1.unit.grade }
        guard let first = candidates.first else { return false }
        let group = rules.group(of: first.cell, in: battle.grid).filter { $0 != first.cell }
        guard let from = group.first else { return false }
        if case .success = battle.merge(from: from, onto: first.cell) { return true }
        return false
    }

    /// 짝이 없는(합성 가능성이 가장 낮은) 1등급 유닛을 판다
    private func sellWeakest(_ battle: Battle) {
        let units = battle.grid.units.filter { battle.data.unit($0.unit.unitId)?.mythic != true }
        let lowest = units.map(\.unit.grade).min() ?? 1
        guard lowest <= 1 else { return }
        let weakest = units.filter { $0.unit.grade == lowest }
            .min { a, b in
                battle.mergeRules.group(of: a.cell, in: battle.grid).count
                    < battle.mergeRules.group(of: b.cell, in: battle.grid).count
            }
        if let weakest { battle.sell(cell: weakest.cell) }
    }
}

/// 전투 한 판을 끝까지 돌린다 (UI 없이)
public enum HeadlessRunner {
    public static func run(data: GameData, stage: StageDefinition, modifiers: BattleModifiers, seed: UInt64,
                           player: AutoPlayer = AutoPlayer(), maxSeconds: Double = 3600) -> Battle {
        let battle = Battle(data: data, stage: stage, modifiers: modifiers, seed: seed)
        battle.recordsEvents = false
        var player = player
        let limit = Int(maxSeconds / Battle.tick)
        var ticks = 0
        while battle.status == .running && ticks < limit {
            player.update(battle, dt: Battle.tick)
            battle.step()
            ticks += 1
        }
        return battle
    }
}
