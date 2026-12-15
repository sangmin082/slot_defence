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
               "fx_sparkle", "fx_star", "fx_portal"])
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
        // 풀 미리 채우기
        for _ in 0..<40 { enemyPool.append(EnemyNode()) }
        for _ in 0..<30 { projectilePool.append(SKSpriteNode()) }
        for _ in 0..<20 { effectPool.append(SKSpriteNode()) }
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
        session.tick(dt)
        for event in battle.drainEvents() { handle(event) }
        syncUnits()
        syncEnemies()
        syncHighlights()
    }

    // MARK: - 동기화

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
                node.zPosition = 10
                world.addChild(node)
                unitNodes[unit.id] = node
                let delay = session?.spinning == true ? 0.8 : 0
                node.setScale(0.01)
                node.run(.sequence([.wait(forDuration: delay),
                                    .run { [weak self] in self?.summonBurst(at: node.position, grade: unit.grade) },
                                    .scale(to: 1.15, duration: 0.12), .scale(to: 1, duration: 0.1)]))
            }
            node.configure(unit: unit, def: def, size: cellSize - 4)
            node.cell = cell
            if !(dragging && touchCell == cell) {
                let target = cellCenters[cell]
                if node.position != target && node.action(forKey: "move") == nil {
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

    private func syncEnemies() {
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
            node.update(enemy: enemy, heading: battle.path.heading(at: enemy.distance))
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
            unitNodes[unitInstanceId]?.recoil()
            shoot(unitId: unitId, from: CGPoint(x: from.x, y: from.y), to: CGPoint(x: to.x, y: to.y), splash: CGFloat(splash))
        case .damage(let position, let amount, let critical):
            damageNumber(at: CGPoint(x: position.x, y: position.y), amount: amount, critical: critical)
        case .enemyKilled(_, let position, let gold, let boss):
            let point = CGPoint(x: position.x, y: position.y)
            puff(at: point, boss: boss)
            AudioManager.shared.play(.enemy_die, volume: 0.35)
            if boss {
                coinText(at: point, gold: gold)
                shake(intensity: 6)
                Haptics.heavyImpact()
            }
        case .skill(let cell, let unitId):
            skillEffect(unitId: unitId, from: cellCenters[cell])
        case .merged(let result):
            for consumed in result.consumed {
                if let node = unitNodes.values.first(where: { $0.cell == consumed }) {
                    node.run(.move(to: cellCenters[result.cell], duration: 0.12))
                }
            }
            mergeBurst(at: cellCenters[result.cell], grade: result.unit.grade)
        case .sold(let cell, let gold):
            coinText(at: cellCenters[cell], gold: gold)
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
        default:
            break
        }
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

    private func shoot(unitId: String, from: CGPoint, to: CGPoint, splash: CGFloat) {
        if unitId == "sword" {
            slash(at: to)
            return
        }
        guard let bullet = projectilePool.popLast() else {
            if splash > 0 { explosion(at: to, radius: splash, color: projectileColor(unitId)) }
            return
        }
        let color = projectileColor(unitId)
        let art = projectileArt(unitId)
        bullet.texture = Textures.art(art.name)
        bullet.size = CGSize(width: art.size, height: art.size)
        bullet.color = color
        bullet.colorBlendFactor = art.tint ? 0.55 : 0
        // 그림은 오른쪽을 향해 그려져 있다
        bullet.zRotation = atan2(to.y - from.y, to.x - from.x)
        bullet.position = from
        bullet.zPosition = 20
        bullet.alpha = 1
        world.addChild(bullet)
        let distance = hypot(to.x - from.x, to.y - from.y)
        let duration = TimeInterval(max(0.06, min(0.22, distance / 900)))
        bullet.run(.sequence([
            .move(to: to, duration: duration),
            .run { [weak self, weak bullet] in
                guard let self, let bullet else { return }
                bullet.removeFromParent()
                self.projectilePool.append(bullet)
                if splash > 0 { self.explosion(at: to, radius: splash, color: color) }
            },
        ]))
    }

    private func projectileArt(_ unitId: String) -> (name: String, size: CGFloat, tint: Bool) {
        switch unitId {
        case "archer": return ("proj_arrow", 18, false)
        case "bomber": return ("proj_bomb", 14, false)
        case "dragon": return ("proj_fire", 18, false)
        case "mage": return ("proj_orb", 13, false)
        default: return ("proj_orb", 13, true)
        }
    }

    private func effectSprite() -> SKSpriteNode? {
        guard let sprite = effectPool.popLast() else { return nil }
        sprite.removeAllActions()
        sprite.alpha = 1
        sprite.setScale(1)
        sprite.zRotation = 0
        sprite.colorBlendFactor = 0
        return sprite
    }

    private func recycle(_ sprite: SKSpriteNode) -> SKAction {
        .run { [weak self, weak sprite] in
            guard let self, let sprite else { return }
            sprite.removeFromParent()
            self.effectPool.append(sprite)
        }
    }

    private func slash(at point: CGPoint) {
        guard let sprite = effectSprite() else { return }
        sprite.texture = Textures.art("fx_hit")
        sprite.size = CGSize(width: 20, height: 20)
        sprite.position = point
        sprite.zPosition = 21
        sprite.zRotation = CGFloat.random(in: -0.8...0.8)
        world.addChild(sprite)
        sprite.run(.sequence([.group([.scale(to: 1.4, duration: 0.12), .fadeOut(withDuration: 0.14)]), recycle(sprite)]))
    }

    private func explosion(at point: CGPoint, radius: CGFloat, color: UIColor) {
        guard let sprite = effectSprite() else { return }
        sprite.texture = Textures.art("fx_explosion")
        sprite.size = CGSize(width: radius * 2, height: radius * 2)
        sprite.alpha = 0.85
        sprite.position = point
        sprite.zPosition = 19
        sprite.setScale(0.3)
        world.addChild(sprite)
        sprite.run(.sequence([.group([.scale(to: 1, duration: 0.15), .fadeOut(withDuration: 0.22)]), recycle(sprite)]))
        if Int.random(in: 0..<3) == 0 { AudioManager.shared.play(.explosion, volume: 0.25) }
    }

    private func puff(at point: CGPoint, boss: Bool) {
        guard let sprite = effectSprite() else { return }
        sprite.texture = Textures.art(boss ? "fx_explosion" : "fx_smoke")
        sprite.size = boss ? CGSize(width: 64, height: 64) : CGSize(width: 22, height: 22)
        sprite.position = point
        sprite.zPosition = 18
        world.addChild(sprite)
        sprite.run(.sequence([.group([.scale(to: 1.5, duration: 0.25), .fadeOut(withDuration: 0.25)]), recycle(sprite)]))
    }

    private func damageNumber(at point: CGPoint, amount: Double, critical: Bool) {
        guard activeLabels < 18, let label = labelPool.popLast() else { return }
        activeLabels += 1
        label.text = formatDamage(amount)
        label.fontColor = critical ? UIColor(red: 1, green: 0.8, blue: 0.2, alpha: 1) : .white
        label.fontSize = critical ? 13 : 10
        label.position = CGPoint(x: point.x + CGFloat.random(in: -6...6), y: point.y + 8)
        label.alpha = 1
        label.setScale(1)
        world.addChild(label)
        label.run(.sequence([
            .group([.moveBy(x: 0, y: 16, duration: 0.5), .sequence([.wait(forDuration: 0.25), .fadeOut(withDuration: 0.25)])]),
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
        let texture = Textures.text("+\(gold)", size: 13, color: UIColor(red: 1, green: 0.85, blue: 0.3, alpha: 1))
        sprite.texture = texture
        sprite.size = texture.size()
        sprite.position = point
        sprite.zPosition = 31
        world.addChild(sprite)
        sprite.run(.sequence([.group([.moveBy(x: 0, y: 24, duration: 0.7), .sequence([.wait(forDuration: 0.4), .fadeOut(withDuration: 0.3)])]),
                              recycle(sprite)]))
    }

    private func summonBurst(at point: CGPoint, grade: Int) {
        AudioManager.shared.play(.summon, volume: 0.7)
        guard let sprite = effectSprite() else { return }
        sprite.texture = Textures.ring(radius: 22, width: 4, color: Theme.gradeUIColor(grade))
        sprite.size = sprite.texture!.size()
        sprite.position = point
        sprite.zPosition = 12
        sprite.setScale(0.4)
        world.addChild(sprite)
        sprite.run(.sequence([.group([.scale(to: 1.5, duration: 0.3), .fadeOut(withDuration: 0.3)]), recycle(sprite)]))
    }

    private func mergeBurst(at point: CGPoint, grade: Int) {
        summonBurst(at: point, grade: grade)
        for index in 0..<6 {
            guard let sprite = effectSprite() else { break }
            sprite.texture = Textures.art("fx_sparkle")
            sprite.size = CGSize(width: 14, height: 14)
            sprite.position = point
            sprite.zPosition = 13
            world.addChild(sprite)
            let angle = CGFloat(index) / 6 * .pi * 2
            sprite.run(.sequence([.group([.moveBy(x: cos(angle) * 30, y: sin(angle) * 30, duration: 0.35),
                                          .fadeOut(withDuration: 0.35)]), recycle(sprite)]))
        }
        if grade >= 4 { shake(intensity: 3) }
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
            shake(intensity: 5)
            AudioManager.shared.play(.explosion, volume: 0.8)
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
                node.zPosition = 10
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
            node.zPosition = 10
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
