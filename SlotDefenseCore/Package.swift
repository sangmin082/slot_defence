// swift-tools-version: 5.9
import PackageDescription

// 슬롯디펜스 Core: UI 에 의존하지 않는 순수 게임 로직.
// 앱(SpriteKit/SwiftUI), 단위 테스트, 밸런스 시뮬레이터(Tools/BalanceSim)가 함께 쓴다.
let package = Package(
    name: "SlotDefenseCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SlotDefenseCore", targets: ["SlotDefenseCore"]),
    ],
    targets: [
        .target(
            name: "SlotDefenseCore",
            resources: [.copy("Resources/Data")]
        ),
        .testTarget(
            name: "SlotDefenseCoreTests",
            dependencies: ["SlotDefenseCore"]
        ),
    ]
)
