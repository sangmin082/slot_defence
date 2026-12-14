/// 테스트·스크린샷용 디버그 조작 (앱의 디버그 모드에서만 호출)
extension Battle {
    public func debugAddGold(_ amount: Int) {
        setGoldForDebug(gold + amount)
    }

    @discardableResult
    public func debugPlace(unitId: String, grade: Int, cell: Int? = nil) -> Int? {
        placeForDebug(unitId: unitId, grade: grade, cell: cell)
    }
}
