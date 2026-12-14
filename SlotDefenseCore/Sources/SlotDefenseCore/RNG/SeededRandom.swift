/// SplitMix64 기반 시드 난수. 같은 시드 → 항상 같은 수열 (기기·OS 무관).
public struct SeededRandom: RandomNumberGenerator, Sendable {
    public private(set) var state: UInt64

    public init(seed: UInt64) {
        state = seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 0..<1 실수
    public mutating func nextDouble() -> Double {
        Double(next() >> 11) * (1.0 / 9_007_199_254_740_992.0)
    }

    /// 0..<upperBound 정수 (upperBound > 0)
    public mutating func nextInt(_ upperBound: Int) -> Int {
        precondition(upperBound > 0)
        return Int(next() % UInt64(upperBound))
    }

    /// 가중치 배열에서 인덱스 하나를 뽑는다. 가중치 합이 0 이면 0.
    public mutating func weightedIndex(_ weights: [Double]) -> Int {
        let total = weights.reduce(0, +)
        guard total > 0 else { return 0 }
        var roll = nextDouble() * total
        for (index, weight) in weights.enumerated() {
            roll -= weight
            if roll < 0 { return index }
        }
        return weights.count - 1
    }

    /// 시드와 인덱스로 독립적인 하위 스트림을 만든다 (n 번째 스핀 결과가 이전 행동과 무관하게 고정되도록).
    public static func derived(seed: UInt64, stream: UInt64, index: UInt64) -> SeededRandom {
        var mixer = SeededRandom(seed: seed ^ (stream &* 0xD1B5_4A32_D192_ED03))
        _ = mixer.next()
        var base = SeededRandom(seed: mixer.next() ^ (index &* 0x9E37_79B9_7F4A_7C15))
        _ = base.next()
        return base
    }

    /// 날짜(yyyyMMdd) 시드. 데일리 챌린지에서 모든 유저가 같은 결과를 얻는다.
    public static func dailySeed(year: Int, month: Int, day: Int) -> UInt64 {
        UInt64(year * 10000 + month * 100 + day)
    }
}
