import SpriteKit
import UIKit

/// 이모지·도형 텍스처를 한 번만 그려서 재사용한다 (SKLabelNode/SKShapeNode 대신 스프라이트로 그려 성능 확보)
@MainActor
enum Textures {
    private static var cache: [String: SKTexture] = [:]

    static func emoji(_ text: String, size: CGFloat) -> SKTexture {
        let key = "e|\(text)|\(size)"
        if let texture = cache[key] { return texture }
        let side = size * 1.25
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { _ in
            let attributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size)]
            let string = NSAttributedString(string: text, attributes: attributes)
            let bounds = string.boundingRect(with: CGSize(width: side * 2, height: side * 2), options: [.usesLineFragmentOrigin], context: nil)
            string.draw(at: CGPoint(x: (side - bounds.width) / 2, y: (side - bounds.height) / 2))
        }
        let texture = SKTexture(image: image)
        cache[key] = texture
        return texture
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

    /// 유닛 칸 배경: 등급 색 테두리 + 안쪽 그라데이션
    static func unitFrame(size: CGFloat, grade: Int) -> SKTexture {
        let key = "u|\(size)|\(grade)"
        if let texture = cache[key] { return texture }
        let color = Theme.gradeUIColor(grade)
        let image = UIGraphicsImageRenderer(size: CGSize(width: size, height: size)).image { context in
            let rect = CGRect(x: 2, y: 2, width: size - 4, height: size - 4)
            let path = UIBezierPath(roundedRect: rect, cornerRadius: size * 0.22)
            let colors = [color.withAlphaComponent(0.55).cgColor, color.withAlphaComponent(0.18).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                context.cgContext.saveGState()
                path.addClip()
                context.cgContext.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size), options: [])
                context.cgContext.restoreGState()
            }
            color.setStroke()
            path.lineWidth = grade >= 4 ? 3 : 2.2
            path.stroke()
        }
        let texture = SKTexture(image: image)
        cache[key] = texture
        return texture
    }

    static func stars(_ count: Int, color: UIColor) -> SKTexture {
        text(String(repeating: "★", count: max(1, count)), size: 9, color: color, weight: .heavy)
    }

    /// 필드 배경: 풀밭 + 적이 도는 길 + 빈 칸 자리
    static func field(size: CGSize, pathInset: CGFloat, cellCenters: [CGPoint], cellSize: CGFloat, chapter: Int) -> SKTexture {
        let palettes: [(UIColor, UIColor)] = [
            (UIColor(red: 0.16, green: 0.33, blue: 0.20, alpha: 1), UIColor(red: 0.10, green: 0.22, blue: 0.14, alpha: 1)),
            (UIColor(red: 0.12, green: 0.27, blue: 0.20, alpha: 1), UIColor(red: 0.07, green: 0.17, blue: 0.13, alpha: 1)),
            (UIColor(red: 0.38, green: 0.25, blue: 0.14, alpha: 1), UIColor(red: 0.24, green: 0.15, blue: 0.09, alpha: 1)),
            (UIColor(red: 0.18, green: 0.17, blue: 0.24, alpha: 1), UIColor(red: 0.10, green: 0.09, blue: 0.15, alpha: 1)),
            (UIColor(red: 0.20, green: 0.30, blue: 0.34, alpha: 1), UIColor(red: 0.11, green: 0.18, blue: 0.22, alpha: 1)),
            (UIColor(red: 0.20, green: 0.28, blue: 0.12, alpha: 1), UIColor(red: 0.12, green: 0.17, blue: 0.07, alpha: 1)),
            (UIColor(red: 0.30, green: 0.30, blue: 0.33, alpha: 1), UIColor(red: 0.17, green: 0.17, blue: 0.20, alpha: 1)),
            (UIColor(red: 0.28, green: 0.14, blue: 0.30, alpha: 1), UIColor(red: 0.16, green: 0.07, blue: 0.18, alpha: 1)),
            (UIColor(red: 0.16, green: 0.22, blue: 0.36, alpha: 1), UIColor(red: 0.08, green: 0.12, blue: 0.22, alpha: 1)),
            (UIColor(red: 0.32, green: 0.10, blue: 0.10, alpha: 1), UIColor(red: 0.18, green: 0.05, blue: 0.06, alpha: 1)),
        ]
        let palette = palettes[(chapter - 1) % palettes.count]
        let image = UIGraphicsImageRenderer(size: size).image { context in
            let cg = context.cgContext
            let colors = [palette.0.cgColor, palette.1.cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                cg.drawRadialGradient(gradient, startCenter: CGPoint(x: size.width / 2, y: size.height / 2), startRadius: 0,
                                      endCenter: CGPoint(x: size.width / 2, y: size.height / 2), endRadius: size.width * 0.75, options: [.drawsAfterEndLocation])
            }
            // 잔디 점
            var seed: UInt64 = 12345
            for _ in 0..<140 {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let x = CGFloat(seed >> 40 & 0x3FF) / 1023 * size.width
                let y = CGFloat(seed >> 20 & 0x3FF) / 1023 * size.height
                UIColor.white.withAlphaComponent(0.05).setFill()
                UIBezierPath(ovalIn: CGRect(x: x, y: y, width: 3, height: 2)).fill()
            }
            // 길
            let pathRect = CGRect(x: pathInset, y: pathInset, width: size.width - pathInset * 2, height: size.height - pathInset * 2)
            let road = UIBezierPath(roundedRect: pathRect, cornerRadius: 10)
            road.lineWidth = 26
            UIColor(red: 0.45, green: 0.36, blue: 0.24, alpha: 0.85).setStroke()
            road.stroke()
            road.lineWidth = 20
            UIColor(red: 0.58, green: 0.47, blue: 0.31, alpha: 0.9).setStroke()
            road.stroke()
            let dashes = UIBezierPath(roundedRect: pathRect, cornerRadius: 10)
            dashes.lineWidth = 1.5
            dashes.setLineDash([6, 8], count: 2, phase: 0)
            UIColor.white.withAlphaComponent(0.25).setStroke()
            dashes.stroke()
            // 칸 (UIKit 좌표는 y 아래쪽이라 뒤집는다)
            for center in cellCenters {
                let rect = CGRect(x: center.x - cellSize / 2 + 2, y: size.height - center.y - cellSize / 2 + 2,
                                  width: cellSize - 4, height: cellSize - 4)
                let slot = UIBezierPath(roundedRect: rect, cornerRadius: cellSize * 0.2)
                UIColor.black.withAlphaComponent(0.22).setFill()
                slot.fill()
                UIColor.white.withAlphaComponent(0.10).setStroke()
                slot.lineWidth = 1
                slot.stroke()
            }
        }
        return SKTexture(image: image)
    }
}
