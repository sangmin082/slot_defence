public enum MergeError: Error, Equatable, Sendable {
    case emptyCell
    case different
    case notEnough
    case maxGrade
    case noMythicUnlocked
}

public struct MergeResult: Equatable, Sendable {
    public var cell: Int
    public var unit: UnitInstance
    /// 재료로 사라진 칸
    public var consumed: [Int]
}

/// 같은 종류 + 같은 등급 3개 → 다음 등급 1기 (종류는 랜덤).
/// 최고 일반 등급(전설) 3개를 합치면 해금된 신화 중 하나가 된다.
public struct MergeRules: Sendable {
    public let data: GameData
    public var unlockedMythics: [String]

    public init(data: GameData, unlockedMythics: [String]) {
        self.data = data
        self.unlockedMythics = unlockedMythics
    }

    public var maxGrade: Int { data.rules.maxGrade }

    func isMythic(_ unitId: String) -> Bool { data.unit(unitId)?.mythic ?? false }

    /// 이 유닛과 합칠 수 있는 칸들 (자기 자신 포함)
    public func group(of cell: Int, in grid: Grid) -> [Int] {
        guard let unit = grid[cell] else { return [] }
        return grid.units.filter { $0.unit.unitId == unit.unitId && $0.unit.grade == unit.grade }.map(\.cell)
    }

    public func check(_ cell: Int, in grid: Grid) -> MergeError? {
        guard let unit = grid[cell] else { return .emptyCell }
        if isMythic(unit.unitId) || unit.grade >= maxGrade { return .maxGrade }
        if group(of: cell, in: grid).count < 3 { return .notEnough }
        if unit.grade + 1 >= maxGrade && unlockedMythics.isEmpty { return .noMythicUnlocked }
        return nil
    }

    public func canMerge(_ cell: Int, in grid: Grid) -> Bool { check(cell, in: grid) == nil }

    /// 합성 가능한 칸 (길게 누르기 하이라이트용)
    public func mergeableCells(in grid: Grid) -> Set<Int> {
        Set(grid.units.map(\.cell).filter { canMerge($0, in: grid) })
    }

    /// 다음 등급 유닛의 종류를 고른다
    public func promotedUnitId(grade: Int, rng: inout SeededRandom) -> String {
        if grade >= maxGrade, !unlockedMythics.isEmpty {
            return unlockedMythics[rng.nextInt(unlockedMythics.count)]
        }
        let base = data.baseUnits
        return base[rng.nextInt(base.count)].id
    }

    /// `from` 을 `onto` 위에 놓아 합성한다. 결과는 `onto` 칸에 생긴다.
    public func merge(from: Int, onto: Int, grid: inout Grid, nextId: inout Int,
                      rng: inout SeededRandom) -> Result<MergeResult, MergeError> {
        guard let a = grid[from], let b = grid[onto] else { return .failure(.emptyCell) }
        guard from != onto else { return .failure(.notEnough) }
        guard a.unitId == b.unitId, a.grade == b.grade else { return .failure(.different) }
        if let error = check(onto, in: grid) { return .failure(error) }
        // 세 번째 재료: 같은 그룹 중 칸 번호가 가장 작은 것
        guard let third = group(of: onto, in: grid).filter({ $0 != from && $0 != onto }).min() else {
            return .failure(.notEnough)
        }
        let grade = b.grade + 1
        let unitId = promotedUnitId(grade: grade, rng: &rng)
        grid.remove(at: from)
        grid.remove(at: third)
        grid.remove(at: onto)
        let unit = UnitInstance(id: nextId, unitId: unitId, grade: grade)
        nextId += 1
        grid.place(unit, at: onto)
        return .success(MergeResult(cell: onto, unit: unit, consumed: [from, third]))
    }
}
