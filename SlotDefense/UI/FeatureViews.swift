import SlotDefenseCore
import SwiftUI

// MARK: - 축복 문구·그림

enum BlessingText {
    static func name(_ blessing: BlessingDef) -> String { Lang.pick(blessing.nameKo, blessing.nameEn) }

    static func detail(_ blessing: BlessingDef) -> String {
        let percent = Int((blessing.value * 100).rounded())
        let amount = Int(blessing.value.rounded())
        switch blessing.kind {
        case .unitDamage:
            let unit = blessing.unitId.flatMap { AppState.shared.data.unit($0) }?.localizedName ?? ""
            return String(localized: "\(unit) 공격력 +\(percent)%")
        case .allDamage: return String(localized: "모든 유닛 공격력 +\(percent)%")
        case .allSpeed: return String(localized: "모든 유닛 공격 속도 +\(percent)%")
        case .range: return String(localized: "모든 유닛 사거리 +\(percent)%")
        case .spinDiscount: return String(localized: "스핀 비용 -\(amount)")
        case .gold: return String(localized: "즉시 \(amount) 골드")
        case .killGold: return String(localized: "적 처치 골드 +\(amount)")
        }
    }

    static func icon(_ blessing: BlessingDef) -> String {
        switch blessing.kind {
        case .unitDamage: return ArtName.unit(blessing.unitId ?? "sword")
        case .allDamage: return "ic_sword_cross"
        case .allSpeed: return "ic_timer"
        case .range: return "proj_arrow"
        case .spinDiscount: return "upg_spinDiscount"
        case .gold: return "upg_startGold"
        case .killGold: return "ic_skull"
        }
    }

    static func color(_ blessing: BlessingDef) -> Color {
        switch blessing.kind {
        case .unitDamage, .allDamage: return Theme.crimson
        case .allSpeed, .range: return Theme.sky
        case .spinDiscount, .gold, .killGold: return Theme.brass
        }
    }
}

// MARK: - 축복 3택1

struct BlessingPicker: View {
    let wave: Int
    let offer: [BlessingDef]
    let choose: (BlessingDef) -> Void
    @State private var appeared = false

    var body: some View {
        ZStack {
            Theme.nightDeep.opacity(0.78).ignoresSafeArea()
            VStack(spacing: 12) {
                ArtImage("ic_blessing", size: 74)
                    .scaleEffect(appeared ? 1 : 0.4)
                VStack(spacing: 2) {
                    Text("축복을 하나 고르세요").font(.display(26)).foregroundStyle(Theme.parchment).inkOutline(1.6)
                    Text("웨이브 \(wave) 돌파 보상 · 이번 판 동안 유지돼요")
                        .font(.game(13)).foregroundStyle(Theme.parchment.opacity(0.75))
                }
                ForEach(Array(offer.enumerated()), id: \.element.id) { index, blessing in
                    Button { choose(blessing) } label: {
                        BlessingCard(blessing: blessing)
                    }
                    .buttonStyle(PressScaleStyle())
                    .offset(y: appeared ? 0 : 40)
                    .opacity(appeared ? 1 : 0)
                    .animation(.spring(response: 0.4, dampingFraction: 0.75).delay(0.08 * Double(index)), value: appeared)
                }
            }
            .padding(.horizontal, 22)
            .frame(maxWidth: 420)
        }
        .onAppear { withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { appeared = true } }
    }
}

private struct BlessingCard: View {
    let blessing: BlessingDef

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(BlessingText.color(blessing).opacity(0.25))
                Circle().strokeBorder(Theme.ink, lineWidth: 3)
                ArtImage(BlessingText.icon(blessing), size: 46)
            }
            .frame(width: 62, height: 62)
            VStack(alignment: .leading, spacing: 3) {
                Text(BlessingText.name(blessing)).font(.display(20))
                Text(BlessingText.detail(blessing)).font(.game(15)).foregroundStyle(Theme.ink.opacity(0.75))
            }
            .foregroundStyle(Theme.ink)
            Spacer(minLength: 0)
            Text("선택").font(.display(15))
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(Capsule().fill(BlessingText.color(blessing)))
                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
                .foregroundStyle(.white)
        }
        .padding(12)
        .parchment()
        .contentShape(Rectangle())
    }
}

/// 누르면 살짝 작아지는 버튼
struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

// MARK: - 피버 게이지

struct FeverBar: View {
    let ratio: Double
    let active: Bool
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 6) {
            ArtImage("ic_fire", size: 20)
                .scaleEffect(active && pulse ? 1.2 : 1)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.nightDeep)
                    Capsule()
                        .fill(LinearGradient(colors: active ? [Theme.crimson, Theme.brass] : [Theme.brassDark, Theme.brass],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(ratio > 0 ? 8 : 0, (proxy.size.width - 4) * ratio))
                        .padding(.leading, 2)
                        .animation(.easeOut(duration: 0.25), value: ratio)
                    Capsule().strokeBorder(Theme.ink, lineWidth: 2.5)
                    if active {
                        Text("FEVER!").font(.display(12)).foregroundStyle(.white).inkOutline(1)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .frame(height: 14)
        }
        .shadow(color: active ? Theme.brass.opacity(pulse ? 0.9 : 0.3) : .clear, radius: 6)
        .onChange(of: active) { _, on in
            if on {
                withAnimation(.easeInOut(duration: 0.35).repeatForever()) { pulse = true }
            } else {
                withAnimation(.easeOut(duration: 0.2)) { pulse = false }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(active ? Text("피버 타임") : Text("피버 게이지 \(Int(ratio * 100))%"))
    }
}

// MARK: - 조합 보너스 칩

struct SynergyChips: View {
    let chips: [SynergyChip]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(chips.prefix(3)) { chip in
                let active = chip.bonus > 0
                HStack(spacing: 2) {
                    ArtImage(ArtName.unit(chip.unitId), size: 20)
                    if active {
                        Text("+\(Int((chip.bonus * 100).rounded()))%").font(.display(12)).monospacedDigit()
                    } else {
                        Text("\(chip.count)/\(chip.next ?? chip.count)").font(.display(12)).monospacedDigit()
                    }
                }
                .padding(.leading, 2).padding(.trailing, 6).padding(.vertical, 1)
                .background(Capsule().fill(active ? Theme.brass : Theme.slateLight))
                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
                .foregroundStyle(active ? Theme.ink : Theme.parchment.opacity(0.85))
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3), value: chips)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("조합 보너스"))
    }
}

/// 피버 중 전장 테두리 불꽃 빛
struct FeverGlow: View {
    @State private var on = false

    var body: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(
                LinearGradient(colors: [Theme.crimson, Theme.brass, Theme.crimson], startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: on ? 7 : 4)
            .shadow(color: Theme.brass, radius: on ? 12 : 4)
            .opacity(on ? 1 : 0.6)
            .allowsHitTesting(false)
            .onAppear { withAnimation(.easeInOut(duration: 0.4).repeatForever()) { on = true } }
    }
}
