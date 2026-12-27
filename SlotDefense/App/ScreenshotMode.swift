import SlotDefenseCore
import SwiftUI

/// 스토어 스크린샷용 디버그 모드: `-screenshot <장면>` 인자로 실행하면 원하는 상황을 바로 연출한다.
/// 저장 데이터는 건드리지 않고(데모 데이터 사용), 광고도 쓰지 않는다.
/// 장면: lobby, stagemap, upgrade, unitinfo, checkin, shop, missions, battle, merge, jackpot, boss, blessing, fever
struct ScreenshotMode {
    let scene: String

    static func fromLaunchArguments() -> ScreenshotMode? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "-screenshot"), index + 1 < arguments.count else { return nil }
        return ScreenshotMode(scene: arguments[index + 1])
    }

    static func demoSave(data: GameData) -> SaveData {
        var save = SaveData()
        save.gems = 1280
        save.tutorialDone = true
        save.attPrompted = true
        for chapter in 1...3 {
            for stage in 1...data.stagesPerChapter {
                save.stars["\(chapter)-\(stage)"] = (chapter * 7 + stage) % 4 == 0 ? 2 : 3
            }
        }
        for stage in 1...6 { save.stars["4-\(stage)"] = stage % 3 == 0 ? 2 : 3 }
        for unit in data.units { save.unitLevels[unit.id] = 8 }
        for kind in SlotUpgradeKind.allCases { save.slotLevels[kind.rawValue] = 4 }
        save.endlessBestWave = 37
        save.checkIn.claimed = 3
        // 도감·스킨·업적 데모
        for (index, enemy) in data.enemies.enumerated() where index % 5 != 4 {
            save.codex.enemyKills[enemy.id] = 40 + index * 23
        }
        for unit in data.baseUnits { save.codex.unitBestGrade[unit.id] = 4 }
        for id in ["dragon", "angel"] { save.codex.unitBestGrade[id] = 5 }
        save.ownedSkins = ["sword_shadow", "archer_frost"]
        save.totals.victories = 48
        save.totals.spins = 760
        save.totals.jackpots = 12
        save.totals.goldGoblins = 9
        save.totals.bestCombo = 64
        return save
    }

    @MainActor
    func apply(to app: AppState) {
        app.mutate { progression in
            progression.refreshMissions(day: app.today)
            for index in progression.save.missions.entries.indices {
                if let def = progression.mission(progression.save.missions.entries[index].id) {
                    progression.save.missions.entries[index].progress = index == 0 ? def.target : def.target / 2
                }
            }
        }
        app.mutate { _ = $0.collectNewAchievements() }
        switch scene {
        case "stagemap":
            app.selectedChapter = 4
            app.route = .stageMap
        case "upgrade": app.route = .upgrade
        case "unitinfo":
            app.demoUnitInfo = "archer"
            app.route = .upgrade
        case "checkin":
            app.demoCheckIn = true
            app.route = .lobby
        case "event":
            app.demoEventSheet = true
            app.route = .lobby
        case "codex", "codexenemies", "achievements":
            app.demoCodexTab = ["codex": 0, "codexenemies": 1, "achievements": 2][scene]
            app.route = .codex
        case "skins":
            app.demoUnitInfo = "sword"
            app.route = .upgrade
        case "shop": app.route = .shop
        case "missions": app.route = .missions
        case "battle", "merge", "jackpot", "boss", "blessing", "fever":
            let stage = scene == "boss" ? app.generator.campaign(chapter: 4, stage: 5) : app.generator.campaign(chapter: 4, stage: 7)
            app.route = .battle(BattleConfig(stage: stage, seed: 2026, demo: scene))
            AudioManager.shared.playMusic(.battle)
        default:
            app.route = .lobby
        }
    }

    /// 전투 장면 꾸미기
    @MainActor
    static func prepare(session: BattleSession, demo: String) {
        let battle = session.battle
        session.paused = false
        let layout: [(String, Int)] = [
            ("archer", 3), ("mage", 2), ("sword", 4), ("dragon", 5), ("bomber", 2), ("archer", 2),
            ("sword", 1), ("mage", 3), ("archer", 1), ("bomber", 3), ("mage", 1), ("sword", 2),
            ("bomber", 1), ("archer", 3), ("sword", 1), ("mage", 2), ("archer", 1),
        ]
        for (index, (unit, grade)) in layout.enumerated() where index < battle.grid.count - 1 {
            battle.debugPlace(unitId: unit, grade: grade, cell: index)
        }
        if demo == "merge" {
            // 같은 유닛 3개를 모아 합성 직전 장면
            battle.sell(cell: 6)
            battle.sell(cell: 14)
            battle.debugPlace(unitId: "archer", grade: 1, cell: 6)
            battle.debugPlace(unitId: "archer", grade: 1, cell: 14)
        }
        battle.debugAddGold(640)
        // 적을 미리 깔아 둔다
        let enemies = ["goblin", "wolf", "orc", "bat"]
        for (index, enemy) in enemies.enumerated() {
            // 스크린샷 동안 바로 죽지 않도록 체력을 크게 올린다
            // 루프 전체에 고르게 퍼지도록 종류마다 시작 위치를 나눈다
            battle.debugSpawn(enemy, count: demo == "boss" ? 5 : 8, spread: 34, hpScale: 60,
                              offset: Double(index) * 300 + 40)
        }
        for _ in 0..<Int(4.0 / Battle.tick) { battle.step() }
        if demo == "boss" {
            battle.debugSpawn("bossOgreKing", count: 1, hpScale: 60, offset: 160)
            session.holdBanner = true
            session.showBanner(String(localized: "보스 등장!"), icon: "ic_skull")
        }
        if demo == "merge" {
            session.select(8)
        }
        if demo == "jackpot" {
            session.debugShowJackpot()
        }
        if demo == "battle" {
            battle.debugFillFever(0.65)
        }
        if demo == "blessing" {
            // 장면이 한 번 그려진 뒤 띄운다 (바로 멈추면 유닛이 그려지지 않는다)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                session.debugShowBlessings(["archerEye", "warCry", "luckyCharm"])
            }
        }
        if demo == "fever" {
            battle.debugStartFever()
            battle.debugSpawnGoldGoblin()
            for _ in 0..<Int(1.2 / Battle.tick) { battle.step() }
            battle.debugSetCombo(27)
            session.holdBanner = true
            session.showBanner(String(localized: "황금 고블린 출현! 놓치지 마세요"), icon: "enemy_goldGoblin")
            // 피버가 끝나기 전에 장면을 멈춰 둔다
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { session.paused = true }
        }
        _ = battle.drainEvents()
        if demo == "fever", let goblin = battle.enemies.last(where: { $0.escapeDistance != nil }) {
            session.scene?.registerGoldGoblin(goblin.id)
        }
        session.refreshHUD()
    }
}
