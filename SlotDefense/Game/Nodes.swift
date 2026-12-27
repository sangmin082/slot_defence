import SlotDefenseCore
import SpriteKit

// SpriteView 가 ignoresSiblingOrder 라서 노드 안의 그리는 순서는 모두 zPosition 으로 정한다.

/// 유닛 공격 모션 종류
enum AttackStyle {
    case melee      // 검: 뒤로 당겼다가 찌르기
    case shoot      // 활: 시위 당김 → 반동
    case cast       // 마법: 깡충 뛰며 시전
    case lob        // 폭탄: 뒤로 젖혔다가 던지기
    case breath     // 용: 몸을 젖혔다가 내뿜기

    static func of(_ unitId: String) -> AttackStyle {
        switch unitId {
        case "sword", "reaper": return .melee
        case "archer", "dragoon": return .shoot
        case "bomber": return .lob
        case "dragon": return .breath
        default: return .cast
        }
    }

    /// 투사체가 손을 떠나기까지 걸리는 시간 (모션의 예비 동작)
    var windUp: TimeInterval {
        switch self {
        case .melee: return 0.06
        case .shoot: return 0.05
        case .cast: return 0.07
        case .lob: return 0.08
        case .breath: return 0.09
        }
    }
}

/// 필드 위 유닛: 칸 판 없이 땅 위에 서 있는다 (그림자 + 등급 빛 + 캐릭터)
///
/// 구조: UnitNode ─ shadow / glow / ring / stars
///                └ rig (좌우 방향 = xScale 부호) ─ body (공격 모션) ─ icon (숨쉬기)
@MainActor
final class UnitNode: SKNode {
    private let shadow: SKSpriteNode
    private let glow: SKSpriteNode
    private let ring: SKSpriteNode
    private let starsSprite = SKSpriteNode()
    private let rig = SKNode()
    private let body = SKNode()
    let icon: SKSpriteNode
    private(set) var unitId = ""
    private(set) var grade = 0
    private var style: AttackStyle = .cast
    var cell = -1

    /// 발이 닿는 높이 (노드 중심 기준)
    private let footY: CGFloat

    init(size: CGFloat) {
        footY = -size * 0.36
        shadow = SKSpriteNode(texture: Textures.circle(radius: 16, color: .black))
        shadow.size = CGSize(width: size * 0.72, height: size * 0.22)
        shadow.alpha = 0.3
        shadow.position = CGPoint(x: 0, y: footY)
        shadow.zPosition = 0
        glow = SKSpriteNode(texture: Textures.glow())
        glow.size = CGSize(width: size * 1.15, height: size * 0.5)
        glow.position = CGPoint(x: 0, y: footY)
        glow.zPosition = 0.2
        glow.colorBlendFactor = 1
        ring = SKSpriteNode(texture: Textures.ring(radius: 20, width: 3.5, color: .white))
        ring.size = CGSize(width: size * 1.05, height: size * 0.42)
        ring.position = CGPoint(x: 0, y: footY)
        ring.zPosition = 0.4
        ring.colorBlendFactor = 1
        ring.isHidden = true
        icon = SKSpriteNode(texture: nil, size: CGSize(width: size * 1.02, height: size * 1.02))
        icon.anchorPoint = CGPoint(x: 0.5, y: 0.06)
        icon.zPosition = 1
        super.init()
        addChild(shadow)
        addChild(glow)
        addChild(ring)
        rig.position = CGPoint(x: 0, y: footY)
        rig.zPosition = 1
        addChild(rig)
        rig.addChild(body)
        body.addChild(icon)
        starsSprite.position = CGPoint(x: 0, y: footY - 4)
        starsSprite.zPosition = 3
        addChild(starsSprite)
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    func configure(unit: UnitInstance, def: UnitDef, size: CGFloat) {
        guard unit.unitId != unitId || unit.grade != grade else { return }
        unitId = unit.unitId
        grade = unit.grade
        style = AttackStyle.of(def.id)
        icon.texture = Textures.art(ArtName.unit(def.id))
        let starTexture = Textures.stars(def.mythic ? 5 : unit.grade, color: .white)
        starsSprite.texture = starTexture
        starsSprite.size = CGSize(width: starTexture.size().width * 0.7, height: starTexture.size().height * 0.7)

        // 등급 빛: 일반은 없음, 높을수록 진하게, 전설 이상은 맥동
        let color = Theme.gradeUIColor(unit.grade)
        glow.color = color
        glow.removeAllActions()
        glow.isHidden = unit.grade <= 1
        glow.alpha = [0, 0, 0.55, 0.7, 0.85, 1][min(5, unit.grade)]
        if unit.grade >= 4 {
            glow.run(.repeatForever(.sequence([.fadeAlpha(to: 0.5, duration: 0.7), .fadeAlpha(to: 1, duration: 0.7)])))
        }

        // 숨쉬기: 캐릭터마다 박자를 다르게
        icon.removeAction(forKey: "idle")
        icon.setScale(1)
        let period = TimeInterval.random(in: 0.55...0.75)
        let up = SKAction.group([.scaleX(to: 0.97, duration: period), .scaleY(to: 1.05, duration: period)])
        let down = SKAction.group([.scaleX(to: 1.0, duration: period), .scaleY(to: 0.98, duration: period)])
        up.timingMode = .easeInEaseOut
        down.timingMode = .easeInEaseOut
        icon.run(.sequence([.wait(forDuration: .random(in: 0...0.6)), .repeatForever(.sequence([up, down]))]), withKey: "idle")
    }

    func setHighlight(_ on: Bool, gold: Bool) {
        ring.isHidden = !on
        ring.color = gold ? UIColor(Theme.brass) : .white
        if on && ring.action(forKey: "pulse") == nil {
            ring.run(.repeatForever(.sequence([.fadeAlpha(to: 0.45, duration: 0.3), .fadeAlpha(to: 1, duration: 0.3)])), withKey: "pulse")
        } else if !on {
            ring.removeAction(forKey: "pulse")
            ring.alpha = 1
        }
    }

    /// 공격 모션. 반환값: 투사체가 손을 떠날 때까지의 시간
    @discardableResult
    func attack(toward target: CGPoint) -> TimeInterval {
        // 유닛과 목표 모두 world 좌표
        let dx = target.x - position.x, dy = target.y - position.y
        // 적 쪽을 바라본다 (그림은 오른쪽을 보고 있다고 가정)
        if abs(dx) > 4 { rig.xScale = dx < 0 ? -1 : 1 }
        guard body.action(forKey: "attack") == nil else { return style.windUp }
        let length = max(1, hypot(dx, dy))
        // rig 가 좌우로 뒤집혀 있으면 로컬 좌표도 뒤집힌다
        let ux = dx / length * rig.xScale, uy = dy / length

        let action: SKAction
        switch style {
        case .melee:
            let back = SKAction.group([.move(to: CGPoint(x: -ux * 4, y: -uy * 2), duration: 0.06),
                                       .scaleX(to: 1.12, y: 0.9, duration: 0.06)])
            let lunge = SKAction.group([.move(to: CGPoint(x: ux * 12, y: uy * 7), duration: 0.05),
                                        .scaleX(to: 0.88, y: 1.12, duration: 0.05), .rotate(toAngle: -0.25, duration: 0.05)])
            lunge.timingMode = .easeOut
            let settle = SKAction.group([.move(to: .zero, duration: 0.14), .scale(to: 1, duration: 0.14),
                                         .rotate(toAngle: 0, duration: 0.14)])
            settle.timingMode = .easeInEaseOut
            action = .sequence([back, lunge, settle])
        case .shoot:
            let draw = SKAction.group([.move(to: CGPoint(x: -ux * 3, y: 0), duration: 0.05), .scaleX(to: 0.9, y: 1.06, duration: 0.05)])
            let release = SKAction.group([.move(to: CGPoint(x: ux * 2, y: 1), duration: 0.04), .scaleX(to: 1.08, y: 0.95, duration: 0.04)])
            let settle = SKAction.group([.move(to: .zero, duration: 0.1), .scale(to: 1, duration: 0.1)])
            action = .sequence([draw, release, settle])
        case .cast:
            let crouch = SKAction.scaleX(to: 1.1, y: 0.88, duration: 0.05)
            let hop = SKAction.group([.move(to: CGPoint(x: 0, y: 7), duration: 0.08), .scaleX(to: 0.92, y: 1.1, duration: 0.08)])
            hop.timingMode = .easeOut
            let fall = SKAction.group([.move(to: .zero, duration: 0.08), .scale(to: 1, duration: 0.08)])
            fall.timingMode = .easeIn
            let land = SKAction.sequence([.scaleX(to: 1.08, y: 0.93, duration: 0.04), .scale(to: 1, duration: 0.06)])
            action = .sequence([crouch, hop, fall, land])
        case .lob:
            let lean = SKAction.group([.rotate(toAngle: 0.35, duration: 0.08), .move(to: CGPoint(x: -ux * 3, y: 0), duration: 0.08)])
            let toss = SKAction.group([.rotate(toAngle: -0.3, duration: 0.05), .move(to: CGPoint(x: ux * 4, y: 2), duration: 0.05)])
            let settle = SKAction.group([.rotate(toAngle: 0, duration: 0.14), .move(to: .zero, duration: 0.14)])
            settle.timingMode = .easeInEaseOut
            action = .sequence([lean, toss, settle])
        case .breath:
            let rear = SKAction.group([.move(to: CGPoint(x: -ux * 4, y: 3), duration: 0.09), .scaleX(to: 0.92, y: 1.12, duration: 0.09)])
            let blow = SKAction.group([.move(to: CGPoint(x: ux * 6, y: 0), duration: 0.05), .scaleX(to: 1.12, y: 0.9, duration: 0.05)])
            let settle = SKAction.group([.move(to: .zero, duration: 0.16), .scale(to: 1, duration: 0.16)])
            action = .sequence([rear, blow, settle])
        }
        body.run(action, withKey: "attack")
        return style.windUp
    }

    /// 소환·합성 때 땅에 착지하는 모션
    func land() {
        body.removeAction(forKey: "attack")
        body.position = CGPoint(x: 0, y: 18)
        body.setScale(1)
        let fall = SKAction.move(to: .zero, duration: 0.14)
        fall.timingMode = .easeIn
        body.run(.sequence([fall, .scaleX(to: 1.2, y: 0.8, duration: 0.05),
                            .scaleX(to: 0.95, y: 1.06, duration: 0.07), .scale(to: 1, duration: 0.06)]), withKey: "attack")
    }
}

/// 적: 그림 + 그림자 + 체력바. 걷는 모션은 매 프레임 계산한다 (액션을 쌓지 않음).
@MainActor
final class EnemyNode: SKNode {
    let body = SKSpriteNode()
    private let shadow = SKSpriteNode()
    /// 황금 고블린의 금빛 후광
    private let aura = SKSpriteNode()
    let barBack = SKSpriteNode(color: UIColor(Theme.ink), size: CGSize(width: 20, height: 4))
    let barFill = SKSpriteNode(color: .green, size: CGSize(width: 20, height: 3))
    let shieldFill = SKSpriteNode(color: UIColor(red: 0.4, green: 0.75, blue: 1, alpha: 1), size: CGSize(width: 20, height: 2.5))
    private(set) var defId = ""
    private(set) var isBoss = false
    private var flying = false
    private var size: CGFloat = 20
    private var barWidth: CGFloat = 20
    private var lastRatio: CGFloat = -1
    private var lastShield: CGFloat = -1

    // 걷기
    private var phase: CGFloat = 0
    private var stepRate: CGFloat = 9
    private var hopHeight: CGFloat = 3
    private var facing: CGFloat = 1
    private var wasAirborne = false
    // 피격
    private var flashFrames = 0
    private var knock = CGVector.zero
    private var squash: CGFloat = 0

    override init() {
        super.init()
        shadow.texture = Textures.circle(radius: 16, color: .black)
        shadow.zPosition = 0
        shadow.alpha = 0.28
        addChild(shadow)
        aura.texture = Textures.glow()
        aura.color = UIColor(Theme.gold)
        aura.colorBlendFactor = 1
        aura.blendMode = .add
        aura.zPosition = 0.5
        aura.isHidden = true
        addChild(aura)
        body.anchorPoint = CGPoint(x: 0.5, y: 0.08)
        body.zPosition = 1
        addChild(body)
        for bar in [barBack, barFill, shieldFill] { bar.anchorPoint = CGPoint(x: 0, y: 0.5) }
        barBack.zPosition = 2
        barFill.zPosition = 3
        shieldFill.zPosition = 4
        addChild(barBack)
        addChild(barFill)
        addChild(shieldFill)
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    /// 발 위치 (노드 중심 기준). 그림이 길 가운데에 오도록 약간 아래.
    private var footY: CGFloat { -size * 0.5 }

    func configure(enemy: EnemyInstance, def: EnemyDef) {
        defId = def.id
        isBoss = enemy.boss
        flying = enemy.flying
        size = 20 * CGFloat(def.scale) * (enemy.elite && !enemy.boss ? 1.2 : 1)
        body.texture = Textures.art(ArtName.enemy(def.id))
        body.size = CGSize(width: size * 1.45, height: size * 1.45)
        body.colorBlendFactor = 0
        body.alpha = 1
        body.zRotation = 0
        shadow.size = CGSize(width: size * (flying ? 0.7 : 1.05), height: size * (flying ? 0.22 : 0.32))
        shadow.position = CGPoint(x: 0, y: footY)
        shadow.alpha = flying ? 0.16 : 0.28
        barWidth = max(18, size * 1.05)
        let barY = footY + size * 1.45 + (flying ? 12 : 4)
        barBack.size = CGSize(width: barWidth + 2, height: enemy.boss ? 6 : 5)
        barBack.position = CGPoint(x: -barWidth / 2 - 1, y: barY)
        barFill.size = CGSize(width: barWidth, height: enemy.boss ? 4 : 3)
        barFill.position = CGPoint(x: -barWidth / 2, y: barY)
        shieldFill.position = CGPoint(x: -barWidth / 2, y: barY + 4)
        shieldFill.isHidden = enemy.maxShield <= 0
        let golden = enemy.escapeDistance != nil
        aura.isHidden = !golden
        aura.removeAllActions()
        if golden {
            aura.size = CGSize(width: size * 3, height: size * 3)
            aura.position = CGPoint(x: 0, y: footY + size * 0.7)
            aura.alpha = 0.55
            aura.run(.repeatForever(.sequence([.fadeAlpha(to: 0.25, duration: 0.35), .fadeAlpha(to: 0.6, duration: 0.35)])))
        }
        lastRatio = -1
        lastShield = -1
        // 작은 적은 종종걸음, 큰 적은 쿵쿵
        phase = .random(in: 0...(.pi * 2))
        stepRate = enemy.boss ? 4.5 : (flying ? 7 : CGFloat(8 + enemy.baseSpeed * 0.06))
        hopHeight = enemy.boss ? size * 0.06 : size * 0.2
        flashFrames = 0
        knock = .zero
        squash = 0
        zPosition = enemy.flying ? 6 : 5
        removeAllActions()
        // 포털에서 튀어나오기
        setScale(0.2)
        let pop = SKAction.sequence([.scale(to: 1.2, duration: 0.12), .scale(to: 1, duration: 0.1)])
        pop.timingMode = .easeOut
        run(pop)
    }

    /// 반환값: 보스가 땅을 디딘 순간 true (먼지 연출용)
    @discardableResult
    func update(enemy: EnemyInstance, heading: Int, dt: CGFloat) -> Bool {
        let ratio = CGFloat(enemy.hpRatio)
        if abs(ratio - lastRatio) > 0.005 {
            lastRatio = ratio
            barFill.size.width = barWidth * ratio
            barFill.color = ratio > 0.5 ? UIColor(Theme.good)
                : ratio > 0.25 ? UIColor(Theme.brass) : UIColor(Theme.crimson)
        }
        if enemy.maxShield > 0 {
            let shield = CGFloat(enemy.shield / enemy.maxShield)
            if abs(shield - lastShield) > 0.005 {
                lastShield = shield
                shieldFill.size.width = barWidth * shield
                shieldFill.isHidden = shield <= 0
            }
        }
        if heading != 0 { facing = heading > 0 ? -1 : 1 }

        // 걷기/날기 사이클
        if !enemy.isFrozen { phase += dt * stepRate * CGFloat(enemy.slowFactor) }
        var x: CGFloat = 0, y: CGFloat = footY
        var sx: CGFloat = 1, sy: CGFloat = 1, rotation: CGFloat = 0
        var stepped = false
        if flying {
            y += 9 + sin(phase) * 3
            sx = 1 + 0.07 * sin(phase * 2)
            sy = 1 - 0.04 * sin(phase * 2)
            rotation = 0.06 * sin(phase)
        } else {
            let hop = abs(sin(phase))
            y += hop * hopHeight
            let landing = max(0, 1 - hop / 0.22)
            sx = 1 - 0.05 * hop + 0.1 * landing
            sy = 1 + 0.07 * hop - 0.11 * landing
            rotation = 0.09 * cos(phase) * (isBoss ? 0.4 : 1)
            let airborne = hop > 0.3
            if wasAirborne && !airborne { stepped = true }
            wasAirborne = airborne
            shadow.xScale = 1 - 0.2 * hop
        }
        // 피격 반동 (점점 줄어든다)
        x += knock.dx
        y += knock.dy
        sx += squash
        sy -= squash * 0.8
        knock.dx *= 0.78
        knock.dy *= 0.78
        squash *= 0.75

        body.position = CGPoint(x: x, y: y)
        body.xScale = sx * facing
        body.yScale = sy
        body.zRotation = rotation

        if flashFrames > 0 {
            flashFrames -= 1
            body.color = .white
            body.colorBlendFactor = 0.85
        } else if enemy.isFrozen {
            body.color = UIColor(red: 0.5, green: 0.8, blue: 1, alpha: 1)
            body.colorBlendFactor = 0.6
        } else if enemy.isSlowed {
            body.color = UIColor(red: 0.55, green: 0.55, blue: 1, alpha: 1)
            body.colorBlendFactor = 0.3
        } else {
            body.colorBlendFactor = 0
        }
        return stepped && isBoss
    }

    /// 맞았을 때: 하얗게 번쩍 + 찌그러짐 + 밀려남
    func hit(from direction: CGVector, critical: Bool) {
        flashFrames = critical ? 4 : 2
        let push: CGFloat = isBoss ? 1.5 : (critical ? 5 : 3)
        let length = max(1, hypot(direction.dx, direction.dy))
        knock = CGVector(dx: direction.dx / length * push, dy: direction.dy / length * push * 0.5)
        squash = isBoss ? 0.08 : (critical ? 0.28 : 0.18)
    }

    /// 죽는 연출용: 현재 모습 그대로
    var bodyWorldPosition: CGPoint { CGPoint(x: position.x + body.position.x, y: position.y + body.position.y) }
    var bodyTexture: SKTexture? { body.texture }
    var bodySize: CGSize { body.size }
    var facingSign: CGFloat { facing }
}

extension UIColor {
    func lighter(_ amount: CGFloat = 0.25) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return UIColor(red: min(1, r + amount), green: min(1, g + amount), blue: min(1, b + amount), alpha: a)
    }

    func darker(_ amount: CGFloat = 0.25) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        let k = 1 - amount
        return UIColor(red: r * k, green: g * k, blue: b * k, alpha: a)
    }
}
