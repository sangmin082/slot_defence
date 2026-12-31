import Foundation
import Testing
@testable import SlotDefenseCore

@Suite("iCloud 저장 병합")
struct SaveMergeTests {
    private func save(battles: Int, at time: Double, gems: Int) -> SaveData {
        var save = SaveData()
        save.totals.battles = battles
        save.modifiedAt = time
        save.gems = gems
        return save
    }

    @Test func 진행이_많은_쪽의_보석을_쓴다() {
        let phone = save(battles: 40, at: 100, gems: 500)
        let fresh = save(battles: 2, at: 200, gems: 30)
        #expect(phone.merged(with: fresh).gems == 500)
        #expect(fresh.merged(with: phone).gems == 500)
    }

    @Test func 전투_수가_같으면_최근_쪽() {
        let old = save(battles: 10, at: 100, gems: 300)
        let new = save(battles: 10, at: 200, gems: 120)
        #expect(old.merged(with: new).gems == 120)
        #expect(new.merged(with: old).gems == 120)
    }

    @Test func 진행은_사라지지_않는다() {
        var a = save(battles: 20, at: 100, gems: 10)
        a.stars = ["1-1": 3, "1-2": 1]
        a.unitLevels = ["sword": 5]
        a.ownedSkins = ["sword_gold"]
        a.equippedSkins = ["sword": "sword_gold"]
        a.achievements = ["first_clear"]
        a.endlessBestWave = 30
        a.codex.enemyKills = ["orc": 10]
        var b = save(battles: 25, at: 50, gems: 99)
        b.stars = ["1-2": 3, "1-3": 2]
        b.unitLevels = ["sword": 3, "archer": 4]
        b.ownedSkins = ["mage_star"]
        b.achievements = ["chapter_1"]
        b.adsRemoved = true
        b.codex.enemyKills = ["orc": 4, "bat": 2]

        let merged = a.merged(with: b)
        #expect(merged.gems == 99)
        #expect(merged.stars == ["1-1": 3, "1-2": 3, "1-3": 2])
        #expect(merged.unitLevels == ["sword": 5, "archer": 4])
        #expect(Set(merged.ownedSkins) == ["sword_gold", "mage_star"])
        #expect(merged.equippedSkins == ["sword": "sword_gold"] || merged.equippedSkins.isEmpty)
        #expect(Set(merged.achievements) == ["first_clear", "chapter_1"])
        #expect(merged.endlessBestWave == 30)
        #expect(merged.adsRemoved)
        #expect(merged.codex.enemyKills == ["orc": 10, "bat": 2])
        #expect(merged.totals.battles == 25)
        #expect(merged.modifiedAt == 100)
    }

    @Test func 출석은_두번_받지_않는다() {
        var a = save(battles: 5, at: 300, gems: 0)
        a.checkIn.claimed = 3
        a.checkIn.lastDay = 20270103
        var b = save(battles: 9, at: 100, gems: 0)
        b.checkIn.claimed = 2
        b.checkIn.lastDay = 20270102
        let merged = b.merged(with: a)
        #expect(merged.checkIn.claimed == 3)
        #expect(merged.checkIn.lastDay == 20270103)
    }

    @Test func 같은_주_이벤트_보상은_합친다() {
        var a = save(battles: 5, at: 300, gems: 0)
        a.weekly.week = 3
        a.weekly.bestWave = 12
        a.weekly.claimed = [10]
        var b = save(battles: 9, at: 100, gems: 0)
        b.weekly.week = 3
        b.weekly.bestWave = 22
        b.weekly.claimed = [10, 20]
        let merged = a.merged(with: b)
        #expect(merged.weekly.bestWave == 22)
        #expect(merged.weekly.claimed == [10, 20])
    }

    @Test func 병합은_순서와_무관하고_반복해도_같다() {
        var a = save(battles: 7, at: 10, gems: 50)
        a.stars = ["2-1": 2]
        var b = save(battles: 7, at: 20, gems: 70)
        b.slotLevels = ["cost": 2]
        let ab = a.merged(with: b)
        #expect(ab == b.merged(with: a))
        #expect(ab.merged(with: b) == ab)
    }

    @Test func 초기화는_되살아나지_않는다() {
        var old = save(battles: 50, at: 100, gems: 900)
        old.stars = ["1-1": 3]
        var reset = SaveData()
        reset.resetGeneration = 1
        reset.modifiedAt = 200
        #expect(old.merged(with: reset) == reset)
        #expect(reset.merged(with: old) == reset)
    }

    @Test func 새_저장_판별() {
        #expect(SaveData().isFresh)
        #expect(!save(battles: 1, at: 0, gems: 0).isFresh)
    }

    @Test func 수정_시각이_저장된다() throws {
        var save = SaveData()
        save.modifiedAt = 1234.5
        #expect(try SaveData.decode(save.encoded()).modifiedAt == 1234.5)
    }

    @Test func 각성과_보스_러시_기록도_합친다() {
        var a = save(battles: 5, at: 100, gems: 10)
        a.awakenings = ["sword": 2]
        a.bossRushBest = 4
        var b = save(battles: 9, at: 100, gems: 10)
        b.awakenings = ["sword": 1, "mage": 1]
        b.bossRushBest = 7
        let merged = a.merged(with: b)
        #expect(merged.awakenings == ["sword": 2, "mage": 1])
        #expect(merged.bossRushBest == 7)
    }
}
