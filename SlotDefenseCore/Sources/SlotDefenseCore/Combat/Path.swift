public struct Point: Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public func distanceSquared(to other: Point) -> Double {
        let dx = x - other.x
        let dy = y - other.y
        return dx * dx + dy * dy
    }
}

/// 적이 끝없이 도는 사각 루프 경로 (그리드를 둘러쌈). 경로 이탈 없음.
public struct LoopPath: Sendable, Equatable {
    public let minX: Double
    public let minY: Double
    public let maxX: Double
    public let maxY: Double

    public init(rules: GameRules) {
        minX = rules.pathInset
        minY = rules.pathInset
        maxX = rules.fieldWidth - rules.pathInset
        maxY = rules.fieldHeight - rules.pathInset
    }

    public var width: Double { maxX - minX }
    public var height: Double { maxY - minY }
    public var perimeter: Double { 2 * (width + height) }

    /// 왼쪽 위에서 출발해 시계 방향으로 돈다
    public func position(at distance: Double) -> Point {
        var d = distance.truncatingRemainder(dividingBy: perimeter)
        if d < 0 { d += perimeter }
        if d < width { return Point(x: minX + d, y: maxY) }
        d -= width
        if d < height { return Point(x: maxX, y: maxY - d) }
        d -= height
        if d < width { return Point(x: maxX - d, y: minY) }
        d -= width
        return Point(x: minX, y: minY + d)
    }

    /// 진행 방향 (렌더링에서 좌우 반전용): 1 오른쪽, -1 왼쪽, 0 세로
    public func heading(at distance: Double) -> Int {
        var d = distance.truncatingRemainder(dividingBy: perimeter)
        if d < 0 { d += perimeter }
        if d < width { return 1 }
        if d < width + height { return 0 }
        if d < width * 2 + height { return -1 }
        return 0
    }
}
