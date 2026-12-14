/// 별 평가: ⭐ 클리어 / ⭐⭐ 필드 적 수를 제한의 50% 미만으로 유지 / ⭐⭐⭐ 25% 미만 + 기준 시간 안에 클리어
public enum StarRating {
    public static func stars(victory: Bool, maxFieldRatio: Double, time: Double, parTime: Double,
                             rules: GameRules) -> Int {
        guard victory else { return 0 }
        if maxFieldRatio < rules.threeStarRatio && time <= parTime { return 3 }
        if maxFieldRatio < rules.twoStarRatio { return 2 }
        return 1
    }
}
