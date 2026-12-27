import SlotDefenseCore
import SwiftUI

/// 유닛 정보 카드: 그림, 등급, 능력치 막대, 특성, 신화 스킬.
/// 전투 중(선택한 유닛)과 강화 화면에서 연다.
struct UnitInfoCard: View {
    @EnvironmentObject private var app: AppState
    let def: UnitDef
    /// 처음 보여 줄 등급. 일반 유닛은 카드 안에서 등급을 바꿔 볼 수 있다.
    @State var grade: Int
    let onClose: () -> Void
    /// 전투 밖(강화·도감)에서만 스킨을 고른다
    var showsSkins = false

    init(def: UnitDef, grade: Int, showsSkins: Bool = false, onClose: @escaping () -> Void) {
        self.def = def
        self.showsSkins = showsSkins
        _grade = State(initialValue: def.mythic ? 5 : max(1, min(4, grade)))
        self.onClose = onClose
    }

    var body: some View {
        let stats = stats(for: def, grade: grade)
        ZStack {
            Theme.nightDeep.opacity(0.78).ignoresSafeArea()
                .onTapGesture(perform: onClose)
            VStack(spacing: 12) {
                header
                if !def.mythic {
                    HStack(spacing: 6) {
                        ForEach(1...4, id: \.self) { value in
                            Button { withAnimation(.spring(response: 0.25)) { grade = value } } label: {
                                Text(gradeName(value)).font(.display(14))
                                    .frame(maxWidth: .infinity).frame(height: 30)
                                    .chunky(fill: grade == value ? Theme.grade(value) : Theme.nightDeep, radius: 9)
                                    .foregroundStyle(grade == value ? Theme.ink : Theme.parchment.opacity(0.55))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                VStack(spacing: 9) {
                    StatBar(icon: "ic_sword_cross", label: String(localized: "공격력"),
                            value: formatNumber(stats.damage), ratio: stats.damage / maxStat(\.damage))
                    StatBar(icon: "ic_timer", label: String(localized: "공격 속도"),
                            value: String(localized: "\(String(format: "%.1f", stats.attacksPerSecond))회/초"),
                            ratio: stats.attacksPerSecond / maxStat(\.attacksPerSecond))
                    StatBar(icon: "ic_fire", label: String(localized: "초당 피해"),
                            value: formatNumber(stats.dps), ratio: stats.dps / maxStat(\.dps))
                    StatBar(icon: "proj_arrow", label: String(localized: "사거리"),
                            value: "\(Int(stats.range))", ratio: stats.range / maxStat(\.range))
                }
                .padding(12)
                .parchment()
                traits(stats)
                if let note = upgradeNote {
                    Text(note).font(.game(12)).foregroundStyle(Theme.good)
                }
                if showsSkins { SkinPicker(unitId: def.id) }
                Button(String(localized: "닫기"), action: onClose)
                    .buttonStyle(GameButtonStyle(color: Theme.slateLight, textColor: Theme.parchment, fontSize: 17))
            }
            .padding(18)
            .frame(maxWidth: 360)
            .panel()
            .padding(18)
            .transition(.scale(scale: 0.9).combined(with: .opacity))
        }
        .accessibilityAddTraits(.isModal)
    }

    // MARK: - 머리

    private var header: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Theme.grade(grade).opacity(0.35)).frame(width: 96, height: 96).blur(radius: 6)
                Circle().fill(Theme.parchment).frame(width: 84, height: 84)
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
                    .overlay(Circle().inset(by: 5).strokeBorder(Theme.grade(grade), lineWidth: 3))
                ArtImage(ArtName.unit(def.id), size: 76)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(def.localizedName).font(.display(26)).foregroundStyle(Theme.parchment).inkOutline(1.4)
                HStack(spacing: 6) {
                    Text(gradeName(grade)).font(.display(13))
                        .padding(.horizontal, 10).padding(.vertical, 3)
                        .background(Capsule().fill(Theme.grade(grade)))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
                        .foregroundStyle(Theme.ink)
                    HStack(spacing: 1) {
                        ForEach(0..<(def.mythic ? 5 : grade), id: \.self) { _ in ArtImage("ic_star", size: 13) }
                    }
                }
                Text(roleTitle).font(.game(14)).foregroundStyle(Theme.parchment.opacity(0.7))
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - 특성

    @ViewBuilder
    private func traits(_ stats: UnitStats) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            TraitRow(icon: stats.canHitFlying ? "enemy_bat" : "ic_close",
                     text: stats.canHitFlying ? String(localized: "하늘의 적도 공격") : String(localized: "하늘의 적은 공격 못 함"),
                     good: stats.canHitFlying)
            if stats.splashRadius > 0 {
                TraitRow(icon: "fx_explosion", text: String(localized: "광역 공격 · 반경 \(Int(stats.splashRadius))"), good: true)
            } else {
                TraitRow(icon: "fx_hit", text: String(localized: "한 번에 한 마리 공격"), good: true)
            }
            if stats.slowPercent > 0 {
                TraitRow(icon: "fx_smoke",
                         text: String(localized: "맞은 적 이동 속도 -\(stats.slowPercent)% (\(String(format: "%.1f", stats.slowDuration))초)"),
                         good: true)
            }
            if let skill = skillText(stats) {
                TraitRow(icon: "fx_sparkle", text: skill, good: true, highlight: true)
            }
            if let trait = def.trait {
                if grade >= trait.minGrade {
                    TraitRow(icon: "ic_crown", text: TraitText.describe(trait), good: true, highlight: true)
                } else {
                    TraitRow(icon: "ic_lock",
                             text: String(localized: "\(gradeName(trait.minGrade)) 등급부터 · \(TraitText.describe(trait))"))
                        .opacity(0.55)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func skillText(_ stats: UnitStats) -> String? {
        let power = stats.skillPower ?? 0
        let interval = Int(stats.skillInterval ?? 0)
        switch def.role {
        case .mythicNuke:
            return String(localized: "스킬: \(interval)초마다 필드의 모든 적에게 공격력 \(Int(power * 100))% 화염")
        case .mythicBuff:
            return String(localized: "스킬: 필드에 있는 동안 모든 아군 공격 속도 +\(Int(power * 100))%")
        case .mythicFreeze:
            return String(localized: "스킬: \(interval)초마다 모든 적 \(String(format: "%.0f", power))초 빙결 (보스는 둔화)")
        case .mythicExecute:
            return String(localized: "스킬: 체력 \(Int(power * 100))% 미만인 적을 즉시 처치 (보스 제외)")
        case .mythicChain:
            return String(localized: "스킬: \(interval)초마다 체력이 가장 많은 적 \(def.skillTargets ?? 1)마리에게 공격력 \(Int(power * 100))% 번개")
        case .mythicPierce:
            return String(localized: "특수: 방패를 무시하고 보스에게 피해 +\(Int(power * 100))%")
        default:
            return nil
        }
    }

    private var roleTitle: String {
        switch def.role {
        case .melee: return String(localized: "근접 딜러")
        case .ranged: return String(localized: "원거리 딜러")
        case .splash: return String(localized: "광역 마법사")
        case .slowSplash: return String(localized: "광역 + 둔화")
        case .mythicNuke, .mythicBuff, .mythicFreeze, .mythicExecute, .mythicChain, .mythicPierce:
            return String(localized: "신화 유닛")
        }
    }

    // MARK: - 계산

    private func stats(for unit: UnitDef, grade: Int) -> UnitStats {
        UnitStats.compute(unit, grade: grade, rules: app.data.rules,
                          damageMultiplier: app.progression.unitDamageMultiplier(unit.id),
                          speedMultiplier: app.progression.unitSpeedMultiplier(unit.id))
    }

    /// 막대 기준: 같은 등급에서 가장 센 유닛 (신화는 신화끼리)
    private func maxStat(_ key: KeyPath<UnitStats, Double>) -> Double {
        let peers = app.data.units.filter { $0.mythic == def.mythic }
        let best = peers.map { stats(for: $0, grade: grade)[keyPath: key] }.max() ?? 1
        return max(best, 0.0001)
    }

    private var upgradeNote: String? {
        let damage = Int(((app.progression.unitDamageMultiplier(def.id) - 1) * 100).rounded())
        let speed = Int(((app.progression.unitSpeedMultiplier(def.id) - 1) * 100).rounded())
        guard damage > 0 || speed > 0 else { return nil }
        return String(localized: "강화 Lv.\(app.progression.unitLevel(def.id)) 적용 중 · 공격력 +\(damage)% · 공속 +\(speed)%")
    }

    private func formatNumber(_ value: Double) -> String {
        if value >= 10_000 { return String(format: "%.1fK", value / 1000) }
        if value >= 100 { return "\(Int(value.rounded()))" }
        return String(format: "%.1f", value)
    }
}

/// 능력치 한 줄: 아이콘 + 이름 + 막대 + 숫자
struct StatBar: View {
    let icon: String
    let label: String
    let value: String
    let ratio: Double

    var body: some View {
        HStack(spacing: 8) {
            ArtImage(icon, size: 24)
            Text(label).font(.game(14)).foregroundStyle(Theme.ink.opacity(0.75)).frame(width: 64, alignment: .leading)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.parchmentShade)
                    Capsule().fill(Theme.brass)
                        .frame(width: max(10, (proxy.size.width - 4) * min(1, ratio)))
                        .padding(.leading, 2)
                        .animation(.spring(response: 0.3), value: ratio)
                    Capsule().strokeBorder(Theme.ink, lineWidth: 2.5)
                }
            }
            .frame(height: 14)
            Text(value).font(.display(15)).monospacedDigit().foregroundStyle(Theme.ink)
                .frame(width: 70, alignment: .trailing)
                .contentTransition(.numericText())
        }
    }
}

struct TraitRow: View {
    let icon: String
    let text: String
    var good = true
    var highlight = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ArtImage(icon, size: 22)
            Text(text).font(.game(14))
                .foregroundStyle(highlight ? Theme.brass : (good ? Theme.parchment : Theme.crimson))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
