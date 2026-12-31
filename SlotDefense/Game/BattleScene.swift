import SlotDefenseCore
import SpriteKit

/// 전투 필드 렌더링 + 그리드 터치(선택·드래그 합성). 게임 규칙은 전부 Core 의 Battle 에 있다.
/// 좌표계는 Core 의 필드 좌표(포인트, y 위쪽)와 1:1 이다.
@MainActor
final class BattleScene: SKScene {
    weak var session: BattleSession?
    private var battle: Battle { session!.battle }

    private let world = SKNode()
    private var unitNodes: [Int: UnitNode] = [:]
    private var enemyNodes: [Int: EnemyNode] = [:]
    private var enemyPool: [EnemyNode] = []
    private var projectilePool: [SKSpriteNode] = []
    private var labelPool: [SKLabelNode] = []
    private var effectPool: [SKSpriteNode] = []
    private var activeLabels = 0
    /// 직전 공격의 투사체가 닿기까지 걸리는 시간 / 출발 지점 (피해 연출을 그때 맞춰 보여 준다)
    private var impactDelay: TimeInterval = 0
    private var impactFrom: CGPoint = .zero
    /// 남은 히트스톱 시간
    private var hitStop: TimeInterval = 0
    /// 화면에 있는 황금 고블린 id
    private var goldGoblins = Set<Int>()
    /// 연속 처치 표시
    private let comboLabel = SKSpriteNode()
    private var shownCombo = 0
    private var lastTime: TimeInterval = 0
    private var cellSize: CGFloat = 46
    private var cellCenters: [CGPoint] = []
    private var highlighted: Set<Int> = []
    private var lastSelected: Int?

    // 드래그
    private var touchCell: Int?
    private var touchStart: CGPoint = .zero
    private var dragging = false
    private var longPressTimer: TimeInterval?

    static func make(session: BattleSession) -> BattleScene {
        let rules = session.battle.rules
        let scene = BattleScene(size: CGSize(width: rules.fieldWidth, height: rules.fieldHeight))
        scene.session = session
        scene.scaleMode = .aspectFit
        scene.backgroundColor = .clear
        session.scene = scene
        return scene
    }

    override func didMove(to view: SKView) {
        guard world.parent == nil else { return }
        let rules = battle.rules
        cellSize = CGFloat(rules.cellSize)
        Textures.preload(battle.data.units.map { ArtName.unit($0.id) }
            + battle.data.enemies.map { ArtName.enemy($0.id) }
            + ["proj_arrow", "proj_orb", "proj_bomb", "proj_fire", "fx_hit", "fx_smoke", "fx_explosion",
               "fx_sparkle", "fx_star", "fx_portal", "sym_coin"])
        cellCenters = battle.unitPositionsByCell.map { CGPoint(x: $0.x, y: $0.y) }
        let background = SKSpriteNode(texture: Textures.field(size: size, pathInset: CGFloat(rules.pathInset),
                                                              cellCenters: cellCenters, cellSize: cellSize,
                                                              chapter: battle.stage.chapter))
        background.position = CGPoint(x: size.width / 2, y: size.height / 2)
        background.size = size
        background.zPosition = -10
        addChild(background)
        addChild(world)
        // 출발 지점 표시
        let gate = SKSpriteNode(texture: Textures.art("fx_portal"))
        gate.size = CGSize(width: 34, height: 34)
        gate.position = CGPoint(x: rules.pathInset, y: rules.fieldHeight - rules.pathInset)
        gate.zPosition = 1
        gate.run(.repeatForever(.rotate(byAngle: -.pi * 2, duration: 3)))
        addChild(gate)
        comboLabel.anchorPoint = CGPoint(x: 1, y: 1)
                // 배너(상단 가운데)에 가리지 않도록 오른쪽 가장자리, 배너 아래
        comboLabel.position = CGPoint(x: size.width - 6, y: size.height - 66)
        comboLabel.zPosition = 60
        comboLabel.alpha = 0
        addChild(comboLabel)
        // 풀 미리 채우기
        for _ in 0..<40 { enemyPool.append(EnemyNode()) }
        for _ in 0..<40 { projectilePool.append(SKSpriteNode()) }
        for _ in 0..<90 { effectPool.append(SKSpriteNode()) }
        for _ in 0..<24 {
            let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            label.fontSize = 11
            label.zPosition = 30
            labelPool.append(label)
        }
    }

    override func update(_ currentTime: TimeInterval) {
        guard let session else { return }
        let dt = lastTime == 0 ? 1.0 / 60.0 : min(0.1, currentTime - lastTime)
        lastTime = currentTime
        if longPressTimer == 0 { longPressTimer = currentTime }
        if let start = longPressTimer, currentTime - start > 0.35, let cell = touchCell, !dragging {
            longPressTimer = nil
            session.select(cell)
            Haptics.impact()
        }
        // 히트스톱: 아주 잠깐 화면을 멈춰 큰 한 방을 강조한다
        if hitStop > 0 {
            hitStop -= dt
            world.speed = hitStop > 0 ? 0.08 : 1
            if hitStop > 0 { return }
        }
        session.tick(dt)
        for event in battle.drainEvents() { handle(event) }
        syncUnits()
        syncEnemies(dt: CGFloat(dt))
        syncHighlights()
        syncCombo()
    }

    /// 스크린샷 모드: 이벤트 없이 황금 고블린으로 표시
    func registerGoldGoblin(_ id: Int) { goldGoblins.insert(id) }

    private func syncCombo() {
        let combo = battle.combo
        guard combo != shownCombo else { return }
        let showFrom = battle.data.features.combo.showFrom
        shownCombo = combo
        if combo >= showFrom {
            // 숫자마다 새 그림이라 캐시에 넣지 않는다
            let texture = Textures.text(String(localized: "\(combo) 콤보"), size: combo >= 50 ? 22 : 18,
                                        color: combo >= 25 ? UIColor(Theme.crimson) : UIColor(Theme.brass), cached: false)
            comboLabel.texture = texture
            comboLabel.size = texture.size()
            comboLabel.removeAction(forKey: "fade")
            comboLabel.alpha = 1
            comboLabel.setScale(1.35)
            comboLabel.run(.scale(to: 1, duration: 0.12))
        } else if comboLabel.alpha > 0 {
            comboLabel.run(.sequence([.wait(forDuration: 0.3), .fadeOut(withDuration: 0.3)]), withKey: "fade")
        }
    }

    // MARK: - 동기화

    /// 아래 줄 유닛이 위 줄 유닛 앞에 그려지도록
    private func unitZ(_ cell: Int) -> CGFloat {
        10 + (size.height - cellCenters[cell].y) / size.height * 3
    }

    private func syncUnits() {
        var seen = Set<Int>()
        for (cell, unit) in battle.grid.units {
            seen.insert(unit.id)
            guard let def = battle.data.unit(unit.unitId) else { continue }
            let node: UnitNode
            if let existing = unitNodes[unit.id] {
                node = existing
            } else {
                node = UnitNode(size: cellSize - 4)
                node.position = cellCenters[cell]
                node.zPosition = unitZ(cell)
                world.addChild(node)
                unitNodes[unit.id] = node
                // 슬롯이 멈춘 뒤 하늘에서 떨어지듯 착지
                let delay = session?.spinning == true ? 0.8 : 0
                node.alpha = 0
                node.run(.sequence([.wait(forDuration: delay),
                                    .run { [weak self, weak node] in
                                        guard let self, let node else { return }
                                        node.alpha = 1
                                        node.land()
                                        self.summonBurst(at: node.position, grade: unit.grade)
                                    }]))
            }
            node.configure(unit: unit, def: def, size: cellSize - 4)
            node.cell = cell
            if !(dragging && touchCell == cell) {
                let target = cellCenters[cell]
                if node.position != target && node.action(forKey: "move") == nil {
                    node.zPosition = unitZ(cell)
                    node.run(.move(to: target, duration: 0.12), withKey: "move")
                }
            }
        }
        for (id, node) in unitNodes where !seen.contains(id) {
            node.removeAllActions()
            node.run(.sequence([.group([.scale(to: 0.2, duration: 0.15), .fadeOut(withDuration: 0.15)]), .removeFromParent()]))
            unitNodes[id] = nil
        }
    }

    private func syncEnemies(dt: CGFloat) {
        var seen = Set<Int>()
        seen.reserveCapacity(battle.enemies.count)
        for enemy in battle.enemies {
            seen.insert(enemy.id)
            let node: EnemyNode
            if let existing = enemyNodes[enemy.id] {
                node = existing
            } else {
                node = enemyPool.popLast() ?? EnemyNode()
                if let def = battle.data.enemy(enemy.defId) { node.configure(enemy: enemy, def: def) }
                world.addChild(node)
                enemyNodes[enemy.id] = node
            }
            let point = battle.enemyPosition(enemy)
            node.position = CGPoint(x: point.x, y: point.y)
            if node.update(enemy: enemy, heading: battle.path.heading(at: enemy.distance), dt: dt) {
                // 보스 발걸음: 먼지 + 살짝 흔들림
                dust(at: CGPoint(x: node.position.x, y: node.position.y - 14), big: true)
                shake(intensity: 1.5)
            }
        }
        for (id, node) in enemyNodes where !seen.contains(id) {
            node.removeFromParent()
            node.removeAllActions()
            enemyPool.append(node)
            enemyNodes[id] = nil
        }
    }

    private func syncHighlights() {
        guard let session else { return }
        let selected = session.selectedCell
        var next = Set<Int>()
        var gold = false
        if let selected, battle.grid[selected] != nil {
            let group = session.mergeableGroup(for: selected)
            if group.count >= 3 {
                next = Set(group)
                gold = true
            } else {
                next = [selected]
            }
        }
        if dragging, let from = touchCell {
            let group = session.mergeableGroup(for: from)
            if group.count >= 3 { next = Set(group); gold = true }
        }
        if next != highlighted || selected != lastSelected {
            highlighted = next
            lastSelected = selected
            for node in unitNodes.values {
                node.setHighlight(next.contains(node.cell), gold: gold)
            }
        }
        session.checkTutorialMerge()
    }

    // MARK: - 이벤트 연출

    private func handle(_ event: BattleEvent) {
        switch event {
        case .attack(let unitInstanceId, let unitId, let from, let to, let splash):
            let fromPoint = CGPoint(x: from.x, y: from.y)
            let toPoint = CGPoint(x: to.x, y: to.y)
            let windUp = unitNodes[unitInstanceId]?.attack(toward: toPoint) ?? 0
            let flight = shoot(unitId: unitId, from: fromPoint, to: toPoint, splash: CGFloat(splash), delay: windUp)
            // 이어지는 피해 이벤트는 투사체가 닿는 순간에 보여 준다
            impactDelay = windUp + flight
            impactFrom = fromPoint
        case .damage(let position, let amount, let critical):
            let point = CGPoint(x: position.x, y: position.y)
            let target = nearestEnemy(to: point)
            let direction = CGVector(dx: point.x - impactFrom.x, dy: point.y - impactFrom.y)
            let show = { [weak self, weak target] in
                guard let self else { return }
                target?.hit(from: direction, critical: critical)
                self.damageNumber(at: point, amount: amount, critical: critical)
            }
            if impactDelay > 0.01 {
                run(.sequence([.wait(forDuration: impactDelay), .run(show)]))
            } else {
                show()
            }
        case .enemyKilled(let id, let position, let gold, let boss):
            let point = CGPoint(x: position.x, y: position.y)
            let delay = impactDelay
            if let node = enemyNodes[id] { deathTumble(node, delay: delay) }
            let golden = goldGoblins.remove(id) != nil
            run(.sequence([.wait(forDuration: delay), .run { [weak self] in
                guard let self else { return }
                if golden {
                    self.coinPop(at: point, big: true)
                    self.coinText(at: point, gold: gold)
                    self.shake(intensity: 4)
                    AudioManager.shared.play(.coin)
                    Haptics.success()
                    self.session?.showBanner(String(localized: "황금 고블린 처치! +\(gold) 골드"), icon: "enemy_goldGoblin")
                }
                self.puff(at: point, boss: boss)
                self.coinPop(at: point, big: boss)
                AudioManager.shared.play(.enemy_die, volume: 0.35)
                if boss {
                    self.coinText(at: point, gold: gold)
                    self.shake(intensity: 8)
                    self.hitStop = 0.14
                    Haptics.heavyImpact()
                }
            }]))
        case .skill(let cell, let unitId):
            skillEffect(unitId: unitId, from: cellCenters[cell])
        case .merged(let result):
            for consumed in result.consumed {
                if let node = unitNodes.values.first(where: { $0.cell == consumed }) {
                    // 합쳐지는 유닛들이 가운데로 뛰어든다
                    let target = cellCenters[result.cell]
                    let jump = SKAction.group([.move(to: target, duration: 0.16),
                                               .sequence([.moveBy(x: 0, y: 10, duration: 0.08), .moveBy(x: 0, y: -10, duration: 0.08)])])
                    node.run(jump)
                }
            }
            run(.sequence([.wait(forDuration: 0.14), .run { [weak self] in
                guard let self else { return }
                self.mergeBurst(at: self.cellCenters[result.cell], grade: result.unit.grade)
            }]))
        case .sold(let cell, let gold):
            coinText(at: cellCenters[cell], gold: gold)
            coinPop(at: cellCenters[cell], big: false)
        case .waveStarted(let number, let boss, let sealed, let speedUp):
            if boss {
                AudioManager.shared.play(.boss)
                session?.showBanner(String(localized: "보스 등장!"), icon: "ic_skull")
                shake(intensity: 4)
                Haptics.warning()
            } else if let sealed {
                session?.showBanner(String(localized: "저주! 심볼 봉인"), icon: ArtName.symbol(sealed))
            } else if speedUp {
                session?.showBanner(String(localized: "폭풍 웨이브! 적이 빨라져요"), icon: "ic_fire")
            } else if number > 1 {
                session?.showBanner(String(localized: "웨이브 \(number)"))
            }
        case .revived:
            for _ in 0..<3 { shake(intensity: 3) }
        case .goldGoblinAppeared(let id):
            goldGoblins.insert(id)
            AudioManager.shared.play(.coin, volume: 0.8)
            Haptics.tap()
            session?.showBanner(String(localized: "황금 고블린 출현! 놓치지 마세요"), icon: "enemy_goldGoblin")
        case .enemyEscaped(let id):
            if goldGoblins.remove(id) != nil {
                if let node = enemyNodes[id] { puff(at: node.position, boss: false) }
                session?.showBanner(String(localized: "황금 고블린이 달아났어요"), icon: "enemy_goldGoblin")
            }
        case .comboMilestone(let count, let gold):
            let point = CGPoint(x: comboLabel.position.x - comboLabel.size.width / 2, y: comboLabel.position.y - 30)
            coinText(at: point, gold: gold)
            Haptics.success()
            AudioManager.shared.play(.coin, volume: 0.6)
            if count >= 50 { shake(intensity: 3) }
        case .feverStarted:
            AudioManager.shared.play(.jackpot, volume: 0.6)
            Haptics.heavyImpact()
            shake(intensity: 3)
            for node in unitNodes.values {
                mergeBurst(at: node.position, grade: 1)
            }
            session?.showBanner(String(localized: "피버 타임! 공격 속도 UP"), icon: "ic_fire")
        case .blessingChosen:
            for node in unitNodes.values {
                mergeBurst(at: node.position, grade: 3)
            }
        default:
            break
        }
    }

    private func nearestEnemy(to point: CGPoint) -> EnemyNode? {
        var best: EnemyNode?
        var bestDistance: CGFloat = 26 * 26
        for node in enemyNodes.values {
            let dx = node.position.x - point.x, dy = node.position.y - point.y
            let distance = dx * dx + dy * dy
            if distance < bestDistance {
                bestDistance = distance
                best = node
            }
        }
        return best
    }

    private func projectileColor(_ unitId: String) -> UIColor {
        switch unitId {
        case "archer": return UIColor(red: 0.95, green: 0.9, blue: 0.6, alpha: 1)
        case "mage": return UIColor(red: 0.75, green: 0.45, blue: 1, alpha: 1)
        case "bomber": return UIColor(red: 1, green: 0.55, blue: 0.2, alpha: 1)
        case "dragon": return UIColor(red: 1, green: 0.35, blue: 0.1, alpha: 1)
        case "angel": return UIColor(red: 1, green: 0.95, blue: 0.6, alpha: 1)
        case "chrono": return UIColor(red: 0.45, green: 0.85, blue: 1, alpha: 1)
        case "reaper": return UIColor(red: 0.6, green: 1, blue: 0.6, alpha: 1)
        default: return .white
        }
    }

    /// 반환값: 투사체 비행 시간 (근접은 0)
    private func shoot(unitId: String, from: CGPoint, to: CGPoint, splash: CGFloat, delay: TimeInterval) -> TimeInterval {
        let style = AttackStyle.of(unitId)
        if style == .melee {
            run(.sequence([.wait(forDuration: delay), .run { [weak self] in self?.slashEffect(from: from, to: to) }]))
            return 0
        }
        let color = projectileColor(unitId)
        guard let bullet = projectilePool.popLast() else {
            if splash > 0 { explosion(at: to, radius: splash, color: color) }
            return 0
        }
        let art = projectileArt(unitId)
        // 손 높이에서 출발
        let start = CGPoint(x: from.x, y: from.y + 6)
        let dx = to.x - start.x, dy = to.y - start.y
        let distance = hypot(dx, dy)
        let angle = atan2(dy, dx)
        let flight: TimeInterval
        let arc: CGFloat
        switch style {
        case .lob:
            flight = TimeInterval(max(0.2, min(0.4, distance / 420)))
            arc = 18 + distance * 0.12
        case .shoot:
            flight = TimeInterval(max(0.08, min(0.22, distance / 800)))
            arc = min(12, distance * 0.07)
        default:
            flight = TimeInterval(max(0.08, min(0.26, distance / 650)))
            arc = 0
        }
        bullet.removeAllActions()
        bullet.texture = Textures.art(art.name)
        bullet.size = CGSize(width: art.size, height: art.size)
        bullet.color = color
        bullet.colorBlendFactor = art.tint ? 0.55 : 0
        bullet.position = start
        bullet.zPosition = 20
        bullet.alpha = 0
        bullet.setScale(1)
        world.addChild(bullet)

        var flightActions: [SKAction] = [.moveBy(x: dx, y: dy, duration: flight)]
        if arc > 0 {
            let up = SKAction.moveBy(x: 0, y: arc, duration: flight / 2)
            up.timingMode = .easeOut
            let down = SKAction.moveBy(x: 0, y: -arc, duration: flight / 2)
            down.timingMode = .easeIn
            flightActions.append(.sequence([up, down]))
        }
        switch style {
        case .lob:
            bullet.zRotation = 0
            flightActions.append(.rotate(byAngle: dx >= 0 ? -.pi * 3 : .pi * 3, duration: flight))
            flightActions.append(.sequence([.scale(to: 1.35, duration: flight / 2), .scale(to: 1, duration: flight / 2)]))
        case .shoot:
            // 포물선을 따라 화살촉이 기울어진다 (그림은 오른쪽을 향해 있음)
            let tilt: CGFloat = arc > 0 ? 0.4 * (dx >= 0 ? 1 : -1) : 0
            bullet.zRotation = angle + tilt
            flightActions.append(.rotate(toAngle: angle - tilt, duration: flight, shortestUnitArc: true))
        case .breath:
            bullet.zRotation = angle
            let count = max(2, Int(flight / 0.03))
            flightActions.append(.repeat(.sequence([.wait(forDuration: 0.03), .run { [weak self, weak bullet] in
                guard let self, let bullet else { return }
                self.ember(at: bullet.position)
            }]), count: count))
        default:
            bullet.zRotation = angle
            flightActions.append(.repeatForever(.sequence([.scale(to: 1.25, duration: 0.06), .scale(to: 0.9, duration: 0.06)])))
        }
        bullet.run(.sequence([
            .wait(forDuration: delay),
            .fadeIn(withDuration: 0.02),
            .group(flightActions),
        ]), withKey: "fly")
        // 비행이 끝나면 회수 + 착탄 (repeatForever 가 섞여 있어 별도 타이머로)
        run(.sequence([.wait(forDuration: delay + 0.02 + flight), .run { [weak self, weak bullet] in
            guard let self, let bullet else { return }
            bullet.removeAllActions()
            bullet.removeFromParent()
            self.projectilePool.append(bullet)
            if splash > 0 {
                self.explosion(at: to, radius: splash, color: color)
            } else {
                self.hitSpark(at: to, big: false)
            }
        }]))
        return flight + 0.02
    }

    private func projectileArt(_ unitId: String) -> (name: String, size: CGFloat, tint: Bool) {
        switch unitId {
        case "archer": return ("proj_arrow", 20, false)
        case "bomber": return ("proj_bomb", 15, false)
        case "dragon": return ("proj_fire", 22, false)
        case "mage": return ("proj_orb", 14, false)
        case "dragoon": return ("proj_arrow", 22, false)
        default: return ("proj_orb", 14, true)
        }
    }

    private func effectSprite() -> SKSpriteNode? {
        guard let sprite = effectPool.popLast() else { return nil }
        sprite.removeAllActions()
        sprite.alpha = 1
        sprite.setScale(1)
        sprite.zRotation = 0
        sprite.colorBlendFactor = 0
        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        return sprite
    }

    private func recycle(_ sprite: SKSpriteNode) -> SKAction {
        .run { [weak self, weak sprite] in
            guard let self, let sprite else { return }
            sprite.removeFromParent()
            self.effectPool.append(sprite)
        }
    }

    /// 검·낫 휘두르기: 초승달 궤적 + 타격 불꽃
    private func slashEffect(from: CGPoint, to: CGPoint) {
        hitSpark(at: to, big: true)
        guard let sprite = effectSprite() else { return }
        sprite.texture = Textures.slash()
        sprite.size = CGSize(width: 36, height: 36)
        sprite.position = to
        sprite.zPosition = 22
        let angle = atan2(to.y - from.y, to.x - from.x)
        sprite.zRotation = angle + 0.5
        sprite.setScale(0.5)
        world.addChild(sprite)
        let swing = SKAction.group([.scale(to: 1.2, duration: 0.1), .rotate(byAngle: -1.0, duration: 0.1)])
        swing.timingMode = .easeOut
        sprite.run(.sequence([swing, .group([.fadeOut(withDuration: 0.1), .scale(to: 1.35, duration: 0.1)]), recycle(sprite)]))
    }

    /// 착탄 불꽃
    private func hitSpark(at point: CGPoint, big: Bool) {
        guard let sprite = effectSprite() else { return }
        sprite.texture = Textures.art("fx_hit")
        let side: CGFloat = big ? 24 : 16
        sprite.size = CGSize(width: side, height: side)
        sprite.position = CGPoint(x: point.x + .random(in: -3...3), y: point.y + .random(in: -3...3))
        sprite.zPosition = 21
        sprite.zRotation = .random(in: 0...(.pi * 2))
        sprite.setScale(0.3)
        world.addChild(sprite)
        sprite.run(.sequence([.scale(to: 1.1, duration: 0.05),
                              .group([.scale(to: 1.3, duration: 0.09), .fadeOut(withDuration: 0.09)]),
                              recycle(sprite)]))
    }

    /// 화염구 꼬리 불씨
    private func ember(at point: CGPoint) {
        guard let sprite = effectSprite() else { return }
        sprite.texture = Textures.circle(radius: 5, color: UIColor(red: 1, green: 0.6, blue: 0.15, alpha: 1), glow: true)
        sprite.size = CGSize(width: 12, height: 12)
        sprite.position = point
        sprite.zPosition = 19
        world.addChild(sprite)
        sprite.run(.sequence([.group([.scale(to: 0.2, duration: 0.2), .fadeOut(withDuration: 0.2),
                                      .moveBy(x: 0, y: 4, duration: 0.2)]), recycle(sprite)]))
    }

    private func explosion(at point: CGPoint, radius: CGFloat, color: UIColor) {
        hitSpark(at: point, big: true)
        dust(at: point, big: radius > 30)
        guard let sprite = effectSprite() else { return }
        sprite.texture = Textures.art("fx_explosion")
        let visual = min(64, radius * 1.5)
        sprite.size = CGSize(width: visual, height: visual)
        sprite.position = point
        sprite.zPosition = 19
        sprite.zRotation = .random(in: -0.4...0.4)
        sprite.setScale(0.2)
        world.addChild(sprite)
        let boom = SKAction.scale(to: 1.05, duration: 0.1)
        boom.timingMode = .easeOut
        sprite.run(.sequence([boom, .group([.scale(to: 1.2, duration: 0.18), .fadeOut(withDuration: 0.18)]), recycle(sprite)]))
        if radius > 30 { shake(intensity: 2) }
        if Int.random(in: 0..<3) == 0 { AudioManager.shared.play(.explosion, volume: 0.25) }
    }

    /// 흙먼지 두 덩이가 양옆으로 퍼진다
    private func dust(at point: CGPoint, big: Bool) {
        for side: CGFloat in [-1, 1] {
            guard let sprite = effectSprite() else { return }
            sprite.texture = Textures.art("fx_smoke")
            let s: CGFloat = big ? 18 : 12
            sprite.size = CGSize(width: s, height: s * 0.8)
            sprite.position = CGPoint(x: point.x + side * 4, y: point.y)
            sprite.zPosition = 4
            sprite.alpha = 0.75
            world.addChild(sprite)
            sprite.run(.sequence([.group([.moveBy(x: side * (big ? 16 : 10), y: 3, duration: 0.3),
                                          .scale(to: 1.4, duration: 0.3), .fadeOut(withDuration: 0.3)]), recycle(sprite)]))
        }
    }

    private func puff(at point: CGPoint, boss: Bool) {
        guard let sprite = effectSprite() else { return }
        sprite.texture = Textures.art(boss ? "fx_explosion" : "fx_smoke")
        sprite.size = boss ? CGSize(width: 72, height: 72) : CGSize(width: 24, height: 24)
        sprite.position = point
        sprite.zPosition = 18
        sprite.setScale(0.5)
        world.addChild(sprite)
        sprite.run(.sequence([.group([.scale(to: 1.5, duration: 0.28), .fadeOut(withDuration: 0.28)]), recycle(sprite)]))
    }

    /// 쓰러지는 적: 하얗게 번쩍 → 튕겨 날아가며 빙글 돌고 사라진다
    private func deathTumble(_ node: EnemyNode, delay: TimeInterval) {
        guard let texture = node.bodyTexture, let sprite = effectSprite() else { return }
        sprite.texture = texture
        sprite.size = node.bodySize
        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.08)
        sprite.position = node.bodyWorldPosition
        sprite.xScale = node.facingSign
        sprite.zPosition = 17
        sprite.color = .white
        world.addChild(sprite)
        let side: CGFloat = Bool.random() ? 1 : -1
        let height: CGFloat = node.isBoss ? 10 : 18
        let up = SKAction.moveBy(x: 0, y: height, duration: 0.16)
        up.timingMode = .easeOut
        let down = SKAction.moveBy(x: 0, y: -height - 6, duration: 0.2)
        down.timingMode = .easeIn
        let fly = SKAction.group([
            .moveBy(x: side * (node.isBoss ? 6 : 16), y: 0, duration: 0.36),
            .sequence([up, down]),
            .rotate(byAngle: -side * (node.isBoss ? 0.6 : 2.6), duration: 0.36),
            .scale(to: 0.55, duration: 0.36),
            .sequence([.wait(forDuration: 0.18), .fadeOut(withDuration: 0.18)]),
        ])
        sprite.run(.sequence([
            .wait(forDuration: delay),
            .colorize(withColorBlendFactor: 0.9, duration: 0),
            .scaleX(to: node.facingSign * 1.25, y: 0.8, duration: 0.05),
            .colorize(withColorBlendFactor: 0, duration: 0.05),
            fly,
            recycle(sprite),
        ]))
    }

    /// 금화가 튀어 오른다
    private func coinPop(at point: CGPoint, big: Bool) {
        for index in 0..<(big ? 6 : 1) {
            guard let sprite = effectSprite() else { return }
            sprite.texture = Textures.art("sym_coin")
            sprite.size = CGSize(width: 12, height: 12)
            sprite.position = point
            sprite.zPosition = 30
            world.addChild(sprite)
            let spread = big ? CGFloat(index - 3) * 8 : CGFloat.random(in: -8...8)
            let up = SKAction.moveBy(x: 0, y: 22, duration: 0.18)
            up.timingMode = .easeOut
            let down = SKAction.moveBy(x: 0, y: -10, duration: 0.14)
            down.timingMode = .easeIn
            sprite.run(.sequence([
                .group([.moveBy(x: spread, y: 0, duration: 0.32), .sequence([up, down]),
                        .sequence([.scaleX(to: 0.2, y: 1, duration: 0.08), .scaleX(to: 1, y: 1, duration: 0.08),
                                   .scaleX(to: 0.2, y: 1, duration: 0.08), .scaleX(to: 1, y: 1, duration: 0.08)])]),
                .fadeOut(withDuration: 0.12),
                recycle(sprite),
            ]))
        }
    }

    private func damageNumber(at point: CGPoint, amount: Double, critical: Bool) {
        guard activeLabels < 18, let label = labelPool.popLast() else { return }
        activeLabels += 1
        let custom = Lang.usesSystemFont ? nil : UIFont(name: "BlackHanSans-Regular", size: critical ? 15 : 11)
        let font = custom ?? UIFont.boldSystemFont(ofSize: critical ? 15 : 11)
        let color = critical ? UIColor(Theme.brass) : UIColor.white
        label.attributedText = NSAttributedString(string: formatDamage(amount), attributes: [
            .font: font, .foregroundColor: color, .strokeColor: UIColor(Theme.ink), .strokeWidth: -6.0,
        ])
        label.position = CGPoint(x: point.x + .random(in: -6...6), y: point.y + 12)
        label.alpha = 1
        label.setScale(0.3)
        label.zRotation = critical ? .random(in: -0.15...0.15) : 0
        world.addChild(label)
        let drift = CGFloat.random(in: -8...8)
        let pop = SKAction.group([.scale(to: critical ? 1.4 : 1.2, duration: 0.07), .moveBy(x: drift * 0.3, y: 8, duration: 0.07)])
        pop.timingMode = .easeOut
        label.run(.sequence([
            pop,
            .scale(to: 1, duration: 0.08),
            .group([.moveBy(x: drift, y: 12, duration: 0.42), .sequence([.wait(forDuration: 0.22), .fadeOut(withDuration: 0.2)])]),
            .run { [weak self, weak label] in
                guard let self, let label else { return }
                label.removeFromParent()
                self.labelPool.append(label)
                self.activeLabels -= 1
            },
        ]))
    }

    private func formatDamage(_ value: Double) -> String {
        if value >= 1_000_000 { return String(format: "%.1fM", value / 1_000_000) }
        if value >= 10_000 { return String(format: "%.0fK", value / 1000) }
        if value >= 1000 { return String(format: "%.1fK", value / 1000) }
        return String(Int(value.rounded()))
    }

    private func coinText(at point: CGPoint, gold: Int) {
        guard let sprite = effectSprite() else { return }
        let texture = Textures.text("+\(gold)", size: 14, color: UIColor(Theme.brass))
        sprite.texture = texture
        sprite.size = texture.size()
        sprite.position = point
        sprite.zPosition = 31
        sprite.setScale(0.4)
        world.addChild(sprite)
        sprite.run(.sequence([.scale(to: 1.2, duration: 0.08), .scale(to: 1, duration: 0.08),
                              .group([.moveBy(x: 0, y: 22, duration: 0.6), .sequence([.wait(forDuration: 0.35), .fadeOut(withDuration: 0.25)])]),
                              recycle(sprite)]))
    }

    private func summonBurst(at point: CGPoint, grade: Int) {
        AudioManager.shared.play(.summon, volume: 0.7)
        dust(at: CGPoint(x: point.x, y: point.y - 14), big: false)
        guard let sprite = effectSprite() else { return }
        sprite.texture = Textures.ring(radius: 22, width: 4, color: Theme.gradeUIColor(grade))
        sprite.size = CGSize(width: 48, height: 20)
        sprite.position = CGPoint(x: point.x, y: point.y - 14)
        sprite.zPosition = 9
        sprite.setScale(0.4)
        world.addChild(sprite)
        sprite.run(.sequence([.group([.scale(to: 1.6, duration: 0.3), .fadeOut(withDuration: 0.3)]), recycle(sprite)]))
    }

    private func mergeBurst(at point: CGPoint, grade: Int) {
        summonBurst(at: point, grade: grade)
        for index in 0..<8 {
            guard let sprite = effectSprite() else { break }
            sprite.texture = Textures.art(index % 2 == 0 ? "fx_sparkle" : "fx_star")
            sprite.size = CGSize(width: 14, height: 14)
            sprite.position = point
            sprite.zPosition = 13
            world.addChild(sprite)
            let angle = CGFloat(index) / 8 * .pi * 2
            let burst = SKAction.group([.moveBy(x: cos(angle) * 34, y: sin(angle) * 34, duration: 0.4),
                                        .rotate(byAngle: .pi, duration: 0.4), .fadeOut(withDuration: 0.4)])
            burst.timingMode = .easeOut
            sprite.run(.sequence([burst, recycle(sprite)]))
        }
        if grade >= 4 {
            shake(intensity: 3)
            hitStop = 0.06
        }
    }

    private func skillEffect(unitId: String, from: CGPoint) {
        let color: UIColor = unitId == "chrono" ? UIColor(red: 0.4, green: 0.8, blue: 1, alpha: 1)
            : UIColor(red: 1, green: 0.45, blue: 0.1, alpha: 1)
        let flash = SKSpriteNode(color: color, size: size)
        flash.position = CGPoint(x: size.width / 2, y: size.height / 2)
        flash.alpha = 0.35
        flash.zPosition = 40
        addChild(flash)
        flash.run(.sequence([.fadeOut(withDuration: 0.4), .removeFromParent()]))
        if unitId == "dragon" {
            shake(intensity: 6)
            hitStop = 0.08
            AudioManager.shared.play(.explosion, volume: 0.8)
            for node in enemyNodes.values.prefix(12) {
                explosion(at: node.position, radius: 14, color: color)
            }
        }
    }

    /// hold: 스크린샷 모드에서 연출이 사라지지 않게 멈춰 둔다
    func jackpot(hold: Bool = false) {
        shake(intensity: 8)
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        for index in 0..<16 {
            let sprite = SKSpriteNode(texture: Textures.art(index % 2 == 0 ? "fx_star" : "fx_sparkle"))
            sprite.size = CGSize(width: 24, height: 24)
            sprite.position = center
            sprite.zPosition = 50
            addChild(sprite)
            let angle = CGFloat(index) / 16 * .pi * 2
            if hold {
                sprite.setScale(1.6)
                sprite.run(.group([.moveBy(x: cos(angle) * 150, y: sin(angle) * 120, duration: 0.8),
                                   .rotate(byAngle: .pi * 2, duration: 0.8)]))
                continue
            }
            sprite.run(.sequence([.group([.moveBy(x: cos(angle) * 160, y: sin(angle) * 140, duration: 0.8),
                                          .rotate(byAngle: .pi * 2, duration: 0.8), .fadeOut(withDuration: 0.8)]),
                                  .removeFromParent()]))
        }
    }

    func shake(intensity: CGFloat) {
        guard world.action(forKey: "shake") == nil else { return }
        let moves = (0..<6).map { index -> SKAction in
            let factor = intensity * CGFloat(6 - index) / 6
            return .moveBy(x: CGFloat.random(in: -factor...factor), y: CGFloat.random(in: -factor...factor), duration: 0.03)
        }
        world.run(.sequence(moves + [.move(to: .zero, duration: 0.03)]), withKey: "shake")
    }

    // MARK: - 터치

    private func cell(at point: CGPoint) -> Int? {
        let half = cellSize / 2
        return cellCenters.firstIndex { abs($0.x - point.x) <= half && abs($0.y - point.y) <= half }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first, let session, battle.status == .running else { return }
        let point = touch.location(in: self)
        dragging = false
        touchStart = point
        if let cell = cell(at: point), battle.grid[cell] != nil {
            touchCell = cell
            longPressTimer = 0
        } else {
            touchCell = nil
            longPressTimer = nil
            session.select(nil)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first, let from = touchCell, let unit = battle.grid[from],
              let node = unitNodes[unit.id] else { return }
        let point = touch.location(in: self)
        if !dragging && hypot(point.x - touchStart.x, point.y - touchStart.y) > 8 {
            dragging = true
            longPressTimer = nil
            node.removeAction(forKey: "move")
            node.zPosition = 25
            node.setScale(1.15)
        }
        if dragging { node.position = point }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        defer {
            touchCell = nil
            dragging = false
            longPressTimer = nil
        }
        guard let touch = touches.first, let session, let from = touchCell else { return }
        let point = touch.location(in: self)
        if dragging {
            if let unit = battle.grid[from], let node = unitNodes[unit.id] {
                node.zPosition = unitZ(from)
                node.setScale(1)
            }
            if let target = cell(at: point), target != from {
                session.drop(from: from, onto: target)
            }
        } else {
            session.select(session.selectedCell == from ? nil : from)
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let from = touchCell, let unit = battle.grid[from], let node = unitNodes[unit.id] {
            node.zPosition = unitZ(from)
            node.setScale(1)
        }
        touchCell = nil
        dragging = false
        longPressTimer = nil
    }

    /// 튜토리얼 손가락 위치 계산용: 칸 중심 (씬 좌표 0...1)
    func normalizedCenter(of cell: Int) -> CGPoint {
        CGPoint(x: cellCenters[cell].x / size.width, y: 1 - cellCenters[cell].y / size.height)
    }
}
