/// 그리드 위의 유닛 하나
public struct UnitInstance: Equatable, Sendable, Identifiable {
    public var id: Int
    public var unitId: String
    public var grade: Int
    /// 다음 공격까지 남은 시간
    public var cooldown: Double = 0
    /// 신화 스킬까지 남은 시간
    public var skillCooldown: Double = 0

    public init(id: Int, unitId: String, grade: Int) {
        self.id = id
        self.unitId = unitId
        self.grade = grade
    }
}

/// 유닛 배치 그리드 (기본 6열 × 3행 = 18칸). 칸 번호는 row * columns + column.
public struct Grid: Sendable, Equatable {
    public let columns: Int
    public let rows: Int
    public private(set) var cells: [UnitInstance?]

    public init(columns: Int, rows: Int) {
        self.columns = columns
        self.rows = rows
        cells = Array(repeating: nil, count: columns * rows)
    }

    public var count: Int { cells.count }
    public var isFull: Bool { !cells.contains { $0 == nil } }
    public var isEmpty: Bool { !cells.contains { $0 != nil } }
    public var units: [(cell: Int, unit: UnitInstance)] {
        cells.enumerated().compactMap { index, unit in unit.map { (index, $0) } }
    }
    public var emptyCells: [Int] { cells.indices.filter { cells[$0] == nil } }

    public subscript(cell: Int) -> UnitInstance? {
        get { cells.indices.contains(cell) ? cells[cell] : nil }
        set { if cells.indices.contains(cell) { cells[cell] = newValue } }
    }

    /// 빈칸 중 가운데에 가까운 칸 (소환 위치)
    public func preferredEmptyCell() -> Int? {
        let centerColumn = Double(columns - 1) / 2
        let centerRow = Double(rows - 1) / 2
        return emptyCells.min { a, b in
            func distance(_ cell: Int) -> Double {
                let dx = Double(cell % columns) - centerColumn
                let dy = Double(cell / columns) - centerRow
                return dx * dx + dy * dy * 1.5 + Double(cell) * 1e-4
            }
            return distance(a) < distance(b)
        }
    }

    @discardableResult
    public mutating func place(_ unit: UnitInstance, at cell: Int? = nil) -> Int? {
        guard let target = cell ?? preferredEmptyCell(), cells.indices.contains(target), cells[target] == nil else {
            return nil
        }
        cells[target] = unit
        return target
    }

    @discardableResult
    public mutating func remove(at cell: Int) -> UnitInstance? {
        guard cells.indices.contains(cell) else { return nil }
        let unit = cells[cell]
        cells[cell] = nil
        return unit
    }

    /// 두 칸을 맞바꾼다 (빈칸으로 옮기기 포함)
    public mutating func swap(_ a: Int, _ b: Int) {
        guard cells.indices.contains(a), cells.indices.contains(b), a != b else { return }
        cells.swapAt(a, b)
    }

    /// 칸 중심 좌표 (필드 좌표계, y 위쪽)
    public static func cellCenter(_ cell: Int, rules: GameRules) -> Point {
        let column = cell % rules.gridColumns
        let row = cell / rules.gridColumns
        let width = Double(rules.gridColumns) * rules.cellSize
        let height = Double(rules.gridRows) * rules.cellSize
        let originX = (rules.fieldWidth - width) / 2
        let originY = (rules.fieldHeight - height) / 2
        return Point(x: originX + (Double(column) + 0.5) * rules.cellSize,
                     y: originY + height - (Double(row) + 0.5) * rules.cellSize)
    }
}
