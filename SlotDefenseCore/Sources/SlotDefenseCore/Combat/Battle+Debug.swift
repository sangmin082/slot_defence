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

extension Battle {
    /// 테스트·스크린샷용: 원하는 축복을 제시한다
    public func debugOfferBlessings(_ ids: [String]) {
        offerForDebug(ids.compactMap { data.blessing($0) })
    }

    /// 테스트·스크린샷용: 황금 고블린을 바로 부른다
    public func debugSpawnGoldGoblin() { spawnGoldGoblinForDebug() }

    /// 스크린샷용: 피버 게이지를 채운다
    public func debugFillFever(_ ratio: Double) { fillFeverForDebug(ratio) }

    /// 스크린샷용: 피버를 바로 시작한다
    public func debugStartFever() { startFeverForDebug() }

    /// 스크린샷용: 콤보 수를 정한다
    public func debugSetCombo(_ value: Int) { setComboForDebug(value) }
}
