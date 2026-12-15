import SpriteKit
import UIKit

/// 그림·도형 텍스처를 한 번만 그려서 재사용한다 (SKLabelNode/SKShapeNode 대신 스프라이트로 그려 성능 확보)
@MainActor
enum Textures {
    private static var cache: [String: SKTexture] = [:]

    /// Assets.xcassets/Art 의 그림
    static func art(_ name: String) -> SKTexture {
        let key = "a|\(name)"
        if let texture = cache[key] { return texture }
        // UIImage 로 먼저 읽어 두면 첫 프레임부터 그려진다 (SKTexture(imageNamed:) 는 지연 로딩이라 빈 칸이 보일 수 있음)
        let texture = UIImage(named: name).map { SKTexture(image: $0) } ?? SKTexture(imageNamed: name)
        cache[key] = texture
        return texture
    }

    /// 전투 시작 전에 쓸 그림을 미리 읽는다
    static func preload(_ names: [String]) {
        let textures = names.map { art($0) }
        SKTexture.preload(textures) {}
    }

    /// 굵은 숫자/글자 (데미지 숫자 대신 쓰지 않음, 7 심볼 등)
    static func text(_ text: String, size: CGFloat, color: UIColor, weight: UIFont.Weight = .black) -> SKTexture {
        let key = "t|\(text)|\(size)|\(color.description)|\(weight.rawValue)"
        if let texture = cache[key] { return texture }
        let font = UIFont.systemFont(ofSize: size, weight: weight)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: color, .strokeColor: UIColor.black, .strokeWidth: -3.0,
        ]
        let string = NSAttributedString(string: text, attributes: attributes)
        let bounds = string.size()
        let image = UIGraphicsImageRenderer(size: CGSize(width: ceil(bounds.width) + 4, height: ceil(bounds.height) + 2)).image { _ in
            string.draw(at: CGPoint(x: 2, y: 1))
        }
        let texture = SKTexture(image: image)
        cache[key] = texture
        return texture
    }

    static func circle(radius: CGFloat, color: UIColor, glow: Bool = false) -> SKTexture {
        let key = "c|\(radius)|\(color.description)|\(glow)"
        if let texture = cache[key] { return texture }
        let side = radius * 2 + (glow ? radius * 2 : 2)
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { context in
            let rect = CGRect(x: (side - radius * 2) / 2, y: (side - radius * 2) / 2, width: radius * 2, height: radius * 2)
            if glow {
                context.cgContext.setShadow(offset: .zero, blur: radius, color: color.cgColor)
            }
            color.setFill()
            UIBezierPath(ovalIn: rect).fill()
        }
        let texture = SKTexture(image: image)
        cache[key] = texture
        return texture
    }

    static func ring(radius: CGFloat, width: CGFloat, color: UIColor) -> SKTexture {
        let key = "r|\(radius)|\(width)|\(color.description)"
        if let texture = cache[key] { return texture }
        let side = radius * 2 + width * 2
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { _ in
            color.setStroke()
            let path = UIBezierPath(ovalIn: CGRect(x: width, y: width, width: radius * 2, height: radius * 2))
            path.lineWidth = width
            path.stroke()
        }
        let texture = SKTexture(image: image)
        cache[key] = texture
        return texture
    }

    /// 유닛 칸 배경: 잉크 외곽선 + 등급 색 판 + 아랫단 + 위쪽 반사광
    static func unitFrame(size: CGFloat, grade: Int) -> SKTexture {
        let key = "u|\(size)|\(grade)"
        if let texture = cache[key] { return texture }
        let color = Theme.gradeUIColor(grade)
        let ink = UIColor(Theme.ink)
        let image = UIGraphicsImageRenderer(size: CGSize(width: size, height: size)).image { _ in
            let radius = size * 0.24
            let body = CGRect(x: 2, y: 2, width: size - 4, height: size - 7)
            // 아랫단
            ink.setFill()
            UIBezierPath(roundedRect: body.offsetBy(dx: 0, dy: 3), cornerRadius: radius).fill()
            // 판
            let path = UIBezierPath(roundedRect: body, cornerRadius: radius)
            color.darker(0.25).setFill()
            path.fill()
            let inner = UIBezierPath(roundedRect: body.insetBy(dx: 4, dy: 4).offsetBy(dx: 0, dy: -1), cornerRadius: radius * 0.7)
            color.setFill()
            inner.fill()
            // 반사광
            UIColor.white.withAlphaComponent(0.35).setFill()
            UIBezierPath(roundedRect: CGRect(x: body.minX + 7, y: body.minY + 5, width: body.width * 0.45, height: 3.5),
                         cornerRadius: 2).fill()
            ink.setStroke()
            path.lineWidth = 2.5
            path.stroke()
        }
        let texture = SKTexture(image: image)
        cache[key] = texture
        return texture
    }

    /// 등급 별: ic_star 그림을 나란히
    static func stars(_ count: Int, color: UIColor) -> SKTexture {
        let key = "s|\(count)"
        if let texture = cache[key] { return texture }
        let n = max(1, count)
        let star: CGFloat = 11
        let step: CGFloat = 8
        let image = UIGraphicsImageRenderer(size: CGSize(width: star + step * CGFloat(n - 1), height: star)).image { _ in
            let art = UIImage(named: "ic_star")
            for index in 0..<n {
                art?.draw(in: CGRect(x: CGFloat(index) * step, y: 0, width: star, height: star))
            }
        }
        let texture = SKTexture(image: image)
        cache[key] = texture
        return texture
    }

    /// 필드 배경: 챕터별로 직접 그린 그림 (bg_field_N, 360×300 기준으로 길·칸 위치가 맞춰져 있다)
    static func field(size: CGSize, pathInset: CGFloat, cellCenters: [CGPoint], cellSize: CGFloat, chapter: Int) -> SKTexture {
        let name = "bg_field_\((chapter - 1) % 10 + 1)"
        let image = UIGraphicsImageRenderer(size: size).image { context in
            if let art = UIImage(named: name) {
                art.draw(in: CGRect(origin: .zero, size: size))
            } else {
                UIColor(Theme.night).setFill()
                context.fill(CGRect(origin: .zero, size: size))
            }
        }
        return SKTexture(image: image)
    }
}
