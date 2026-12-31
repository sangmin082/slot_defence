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
    static func text(_ text: String, size: CGFloat, color: UIColor, weight: UIFont.Weight = .black,
                     cached: Bool = true) -> SKTexture {
        let key = "t|\(text)|\(size)|\(color.description)|\(weight.rawValue)"
        if let texture = cache[key] { return texture }
        let custom = Lang.usesSystemFont ? nil : UIFont(name: "BlackHanSans-Regular", size: size)
        let font = custom ?? UIFont.systemFont(ofSize: size, weight: weight)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: color, .strokeColor: UIColor(Theme.ink), .strokeWidth: -5.0,
        ]
        let string = NSAttributedString(string: text, attributes: attributes)
        let bounds = string.size()
        let image = UIGraphicsImageRenderer(size: CGSize(width: ceil(bounds.width) + 4, height: ceil(bounds.height) + 2)).image { _ in
            string.draw(at: CGPoint(x: 2, y: 1))
        }
        let texture = SKTexture(image: image)
        if cached { cache[key] = texture }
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

    /// 발밑 등급 빛: 가운데가 밝은 부드러운 원 (흰색, 노드 color 로 물들인다)
    static func glow() -> SKTexture {
        let key = "glow"
        if let texture = cache[key] { return texture }
        let side: CGFloat = 64
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { context in
            let colors = [UIColor.white.withAlphaComponent(0.9).cgColor, UIColor.white.withAlphaComponent(0.35).cgColor,
                          UIColor.white.withAlphaComponent(0).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.55, 1]) {
                let center = CGPoint(x: side / 2, y: side / 2)
                context.cgContext.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                                                     endCenter: center, endRadius: side / 2, options: [])
            }
        }
        let texture = SKTexture(image: image)
        cache[key] = texture
        return texture
    }

    /// 검 휘두르기 궤적: 잉크 테두리가 있는 초승달 (오른쪽으로 베는 모양)
    static func slash() -> SKTexture {
        let key = "slash"
        if let texture = cache[key] { return texture }
        let side: CGFloat = 96
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { _ in
            let center = CGPoint(x: side * 0.32, y: side / 2)
            let path = UIBezierPath()
            path.addArc(withCenter: center, radius: side * 0.42, startAngle: -.pi * 0.42, endAngle: .pi * 0.42, clockwise: true)
            path.addArc(withCenter: CGPoint(x: center.x - side * 0.06, y: center.y), radius: side * 0.34,
                        startAngle: .pi * 0.38, endAngle: -.pi * 0.38, clockwise: false)
            path.close()
            UIColor(Theme.ink).setStroke()
            path.lineWidth = 5
            path.lineJoinStyle = .round
            path.stroke()
            UIColor.white.setFill()
            path.fill()
            // 안쪽 밝은 노란 줄
            let inner = UIBezierPath()
            inner.addArc(withCenter: center, radius: side * 0.39, startAngle: -.pi * 0.3, endAngle: .pi * 0.3, clockwise: true)
            UIColor(Theme.brass).withAlphaComponent(0.8).setStroke()
            inner.lineWidth = 3
            inner.lineCapStyle = .round
            inner.stroke()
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
