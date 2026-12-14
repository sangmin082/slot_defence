// swift-tools-version: 5.9
import PackageDescription

// 밸런스 시뮬레이터: AI 플레이어로 스테이지를 여러 시드로 돌려 클리어율 등을 CSV 로 낸다.
//   swift run -c release BalanceSim --seeds 1000 --out out/report.csv
let package = Package(
    name: "BalanceSim",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../../SlotDefenseCore")],
    targets: [
        .executableTarget(name: "BalanceSim", dependencies: [.product(name: "SlotDefenseCore", package: "SlotDefenseCore")]),
    ]
)
