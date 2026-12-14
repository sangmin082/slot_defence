import Foundation
import SlotDefenseCore

// 사용법:
//   BalanceSim [--seeds 200] [--chapters 1-10] [--stages 1-15] [--profile none|fair|both]
//              [--data 경로/Data] [--out report.csv] [--endless]
//
// profile
//   none: 강화 0 (유닛 1레벨, 슬롯 강화 0). 신화는 그 챕터 이전에 해금되는 것만.
//   fair: 그 챕터에 도달한 플레이어의 적정 강화 (유닛 1+3×(챕터-1) 레벨, 슬롯 챕터 레벨)

struct Options {
    var seeds = 200
    var chapters = 1...10
    var stages = 1...15
    var profiles = ["none", "fair"]
    var dataDirectory: URL?
    var out = "out/report.csv"
    var endless = false
}

func parseRange(_ text: String) -> ClosedRange<Int> {
    let parts = text.split(separator: "-").compactMap { Int($0) }
    return parts.count == 2 ? parts[0]...parts[1] : parts[0]...parts[0]
}

var options = Options()
var arguments = Array(CommandLine.arguments.dropFirst())
while !arguments.isEmpty {
    let flag = arguments.removeFirst()
    func value() -> String { arguments.isEmpty ? "" : arguments.removeFirst() }
    switch flag {
    case "--seeds": options.seeds = Int(value()) ?? options.seeds
    case "--chapters": options.chapters = parseRange(value())
    case "--stages": options.stages = parseRange(value())
    case "--profile":
        let v = value()
        options.profiles = v == "both" ? ["none", "fair"] : [v]
    case "--data": options.dataDirectory = URL(fileURLWithPath: value())
    case "--out": options.out = value()
    case "--endless": options.endless = true
    default:
        print("알 수 없는 옵션: \(flag)")
        exit(2)
    }
}

let data: GameData
do {
    data = try options.dataDirectory.map { try GameData.load(directory: $0) } ?? GameData.bundled()
} catch {
    print("데이터를 읽지 못했습니다: \(error)")
    exit(1)
}

func save(for profile: String, chapter: Int) -> SaveData {
    var save = SaveData()
    // 이전 챕터까지 클리어 (신화 해금)
    for c in 1..<max(1, chapter) {
        for s in 1...data.stagesPerChapter { save.stars["\(c)-\(s)"] = 1 }
    }
    if profile == "fair" {
        let unitLevel = min(data.upgrades.unit.maxLevel, 1 + 3 * (chapter - 1))
        for unit in data.units { save.unitLevels[unit.id] = unitLevel }
        for kind in SlotUpgradeKind.allCases { save.slotLevels[kind.rawValue] = min(10, chapter) }
    }
    return save
}

struct Row {
    var chapter = 0, stage = 0
    var profile = ""
    var clears = 0, runs = 0
    var stars = 0, remaining = 0.0, maxField = 0.0
    var jackpots = 0, spins = 0, time = 0.0, waves = 0
}

let generator = StageGenerator(data: data)
var jobs: [(String, Int, Int)] = []
for profile in options.profiles {
    for chapter in options.chapters {
        for stage in options.stages { jobs.append((profile, chapter, stage)) }
    }
}

let lock = NSLock()
var rows = [Row](repeating: Row(), count: jobs.count)
let started = Date()
DispatchQueue.concurrentPerform(iterations: jobs.count) { index in
    let (profile, chapter, stage) = jobs[index]
    let progression = Progression(data: data, save: save(for: profile, chapter: chapter))
    let definition = options.endless ? generator.endless(seed: 1) : generator.campaign(chapter: chapter, stage: stage)
    let modifiers = progression.modifiers(for: definition)
    var row = Row(chapter: chapter, stage: stage, profile: profile)
    for seed in 0..<options.seeds {
        let battle = HeadlessRunner.run(data: data, stage: definition, modifiers: modifiers,
                                        seed: UInt64(seed) &* 7919 &+ UInt64(index), maxSeconds: 4000)
        row.runs += 1
        if battle.status == .victory { row.clears += 1 }
        row.stars += battle.stars
        row.remaining += Double(battle.fieldCount)
        row.maxField += battle.stats.maxFieldRatio
        row.jackpots += battle.stats.jackpots
        row.spins += battle.stats.spins
        row.time += battle.time
        row.waves += battle.stats.wavesCleared
    }
    lock.lock()
    rows[index] = row
    lock.unlock()
}

var csv = "profile,chapter,stage,clear_rate,avg_stars,avg_remaining_enemies,avg_max_field_ratio,jackpot_per_100_spins,avg_spins,avg_time_s,avg_waves\n"
for row in rows {
    let n = Double(max(1, row.runs))
    csv += String(format: "%@,%d,%d,%.3f,%.2f,%.1f,%.3f,%.2f,%.1f,%.0f,%.1f\n",
                  row.profile, row.chapter, row.stage, Double(row.clears) / n, Double(row.stars) / n,
                  row.remaining / n, row.maxField / n,
                  row.spins > 0 ? Double(row.jackpots) * 100 / Double(row.spins) : 0,
                  Double(row.spins) / n, row.time / n, Double(row.waves) / n)
}
let outURL = URL(fileURLWithPath: options.out)
try? FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try csv.write(to: outURL, atomically: true, encoding: .utf8)

// 챕터 요약
print("profile chapter clear% (스테이지 평균)  최저 스테이지")
for profile in options.profiles {
    for chapter in options.chapters {
        let chapterRows = rows.filter { $0.profile == profile && $0.chapter == chapter }
        let rates = chapterRows.map { Double($0.clears) / Double(max(1, $0.runs)) }
        let average = rates.reduce(0, +) / Double(max(1, rates.count))
        let worst = chapterRows.min { Double($0.clears) / Double(max(1, $0.runs)) < Double($1.clears) / Double(max(1, $1.runs)) }
        print(String(format: "%@ ch%2d  %5.1f%%   최저 %d-%d %.0f%%", profile, chapter, average * 100,
                     worst?.chapter ?? 0, worst?.stage ?? 0,
                     worst.map { Double($0.clears) / Double(max(1, $0.runs)) * 100 } ?? 0))
    }
}
print(String(format: "%d 판, %.1f초. CSV: %@", rows.reduce(0) { $0 + $1.runs }, Date().timeIntervalSince(started), options.out))
