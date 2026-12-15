import SlotDefenseCore
import SpriteKit

/// 그리드 위 유닛: 등급 색 판 + 유닛 그림 + 등급 별
@MainActor
final class UnitNode: SKNode {
    let frameSprite: SKSpriteNode
    let icon: SKSpriteNode
    let starsSprite: SKSpriteNode
    let highlight: SKSpriteNode
    private(set) var unitId = ""
    private(set) var grade = 0
    var cell = -1

    init(size: CGFloat) {
        frameSprite = SKSpriteNode(texture: nil, size: CGSize(width: size, height: size))
        icon = SKSpriteNode(texture: nil, size: CGSize(width: size * 0.92, height: size * 0.92))
        starsSprite = SKSpriteNode()
        highlight = SKSpriteNode(texture: Textures.ring(radius: size * 0.55, width: 3, color: .white))
        super.init()
        // SpriteView 가 ignoresSiblingOrder 라서 그리는 순서를 zPosition 으로 정해 둔다
        frameSprite.zPosition = 0
        addChild(frameSprite)
        icon.position = CGPoint(x: 0, y: 3)
        icon.zPosition = 1
        addChild(icon)
        starsSprite.position = CGPoint(x: 0, y: -size * 0.36)
        starsSprite.zPosition = 1.5
        addChild(starsSprite)
        highlight.isHidden = true
        highlight.zPosition = 2
        addChild(highlight)
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    func configure(unit: UnitInstance, def: UnitDef, size: CGFloat) {
        guard unit.unitId != unitId || unit.grade != grade else { return }
        unitId = unit.unitId
        grade = unit.grade
        frameSprite.texture = Textures.unitFrame(size: size, grade: unit.grade)
        icon.texture = Textures.art(ArtName.unit(def.id))
        let starTexture = Textures.stars(def.mythic ? 5 : unit.grade, color: Theme.gradeUIColor(unit.grade).lighter())
        starsSprite.texture = starTexture
        starsSprite.size = starTexture.size()
        icon.removeAction(forKey: "aura")
        if unit.grade >= 4 {
            let pulse = SKAction.sequence([.scale(to: 1.08, duration: 0.6), .scale(to: 1.0, duration: 0.6)])
            icon.run(.repeatForever(pulse), withKey: "aura")
        }
    }

    func setHighlight(_ on: Bool, gold: Bool) {
        highlight.isHidden = !on
        highlight.color = gold ? .yellow : .white
        highlight.colorBlendFactor = 1
        if on && highlight.action(forKey: "pulse") == nil {
            highlight.run(.repeatForever(.sequence([.fadeAlpha(to: 0.4, duration: 0.35), .fadeAlpha(to: 1, duration: 0.35)])), withKey: "pulse")
        } else if !on {
            highlight.removeAction(forKey: "pulse")
        }
    }

    /// 공격 반동
    func recoil() {
        guard icon.action(forKey: "recoil") == nil else { return }
        icon.run(.sequence([.scale(by: 1.12, duration: 0.06), .scale(to: 1, duration: 0.08)]), withKey: "recoil")
    }
}

/// 적: 그림 + 체력바 (+방어막바)
@MainActor
final class EnemyNode: SKNode {
    let body = SKSpriteNode()
    let barBack = SKSpriteNode(color: UIColor.black.withAlphaComponent(0.6), size: CGSize(width: 20, height: 3.5))
    let barFill = SKSpriteNode(color: .green, size: CGSize(width: 20, height: 3.5))
    let shieldFill = SKSpriteNode(color: UIColor(red: 0.4, green: 0.75, blue: 1, alpha: 1), size: CGSize(width: 20, height: 2.5))
    private(set) var defId = ""
    private var barWidth: CGFloat = 20
    private var lastRatio: CGFloat = -1
    private var lastShield: CGFloat = -1

    override init() {
        super.init()
        body.zPosition = 0
        addChild(body)
        barBack.anchorPoint = CGPoint(x: 0, y: 0.5)
        barFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        shieldFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        barBack.zPosition = 1
        barFill.zPosition = 2
        shieldFill.zPosition = 3
        addChild(barBack)
        addChild(barFill)
        addChild(shieldFill)
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    func configure(enemy: EnemyInstance, def: EnemyDef) {
        defId = def.id
        let size = 20 * CGFloat(def.scale) * (enemy.elite && !enemy.boss ? 1.2 : 1)
        body.texture = Textures.art(ArtName.enemy(def.id))
        body.size = CGSize(width: size * 1.4, height: size * 1.4)
        body.colorBlendFactor = 0
        body.alpha = 1
        barWidth = max(18, size * 1.05)
        let barY = size * 0.72 + 3
        for bar in [barBack, barFill] {
            bar.size = CGSize(width: barWidth, height: enemy.boss ? 4.5 : 3.5)
            bar.position = CGPoint(x: -barWidth / 2, y: barY)
        }
        shieldFill.position = CGPoint(x: -barWidth / 2, y: barY + 4)
        shieldFill.isHidden = enemy.maxShield <= 0
        lastRatio = -1
        lastShield = -1
        zPosition = enemy.flying ? 6 : 5
        removeAllActions()
        if enemy.flying {
            body.run(.repeatForever(.sequence([.moveBy(x: 0, y: 3, duration: 0.4), .moveBy(x: 0, y: -3, duration: 0.4)])))
        }
        setScale(0.2)
        run(.scale(to: 1, duration: 0.18))
    }

    func update(enemy: EnemyInstance, heading: Int) {
        let ratio = CGFloat(enemy.hpRatio)
        if abs(ratio - lastRatio) > 0.005 {
            lastRatio = ratio
            barFill.size.width = barWidth * ratio
            barFill.color = ratio > 0.5 ? UIColor(red: 0.3, green: 0.9, blue: 0.35, alpha: 1)
                : ratio > 0.25 ? UIColor(red: 0.98, green: 0.8, blue: 0.2, alpha: 1) : UIColor(red: 0.95, green: 0.25, blue: 0.2, alpha: 1)
        }
        if enemy.maxShield > 0 {
            let shield = CGFloat(enemy.shield / enemy.maxShield)
            if abs(shield - lastShield) > 0.005 {
                lastShield = shield
                shieldFill.size.width = barWidth * shield
                shieldFill.isHidden = shield <= 0
            }
        }
        if heading != 0 { body.xScale = heading > 0 ? -abs(body.xScale) : abs(body.xScale) }
        if enemy.isFrozen {
            body.color = UIColor(red: 0.5, green: 0.8, blue: 1, alpha: 1)
            body.colorBlendFactor = 0.6
        } else if enemy.isSlowed {
            body.color = UIColor(red: 0.55, green: 0.55, blue: 1, alpha: 1)
            body.colorBlendFactor = 0.3
        } else {
            body.colorBlendFactor = 0
        }
    }

    func flash() {
        guard body.action(forKey: "flash") == nil else { return }
        body.run(.sequence([.fadeAlpha(to: 0.55, duration: 0.04), .fadeAlpha(to: 1, duration: 0.06)]), withKey: "flash")
    }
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
