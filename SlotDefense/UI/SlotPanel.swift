import SlotDefenseCore
import SwiftUI

/// 하단 슬롯머신: 릴 3개(+HOLD), SPIN, 무료 스핀, 천장 게이지, 골드
struct SlotPanel: View {
    @ObservedObject var session: BattleSession
    let rewardedReady: Bool

    private let symbolPool = ["sword", "archer", "mage", "bomber", "coin", "wild"]

    var body: some View {
        let hud = session.hud
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                GoldLabel(gold: hud.gold)
                Spacer()
                PityGauge(progress: hud.pity, left: hud.pityLeft)
            }
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { index in
                    VStack(spacing: 5) {
                        ReelView(
                            symbol: session.reels[index],
                            finalSymbol: session.lastOutcome?.reels[index] ?? session.reels[index],
                            spinning: session.spinning,
                            stopDelay: 0.45 + Double(index) * 0.2,
                            spinStart: session.spinStartedAt,
                            held: session.holdIndex == index,
                            sealedSymbol: hud.sealedSymbol,
                            pool: symbolPool
                        )
                        if session.isHoldUnlocked {
                            Button {
                                session.toggleHold(index)
                            } label: {
                                Text("HOLD")
                                    .font(.display(12))
                                    .frame(maxWidth: .infinity).padding(.vertical, 4)
                                    .background(Capsule().fill(session.holdIndex == index ? Theme.brass : Theme.ink.opacity(0.55)))
                                    .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
                                    .foregroundStyle(session.holdIndex == index ? Theme.ink : Theme.parchment.opacity(0.85))
                            }
                            .accessibilityLabel(Text("릴 \(index + 1) 고정"))
                        }
                    }
                }
            }
            HStack(spacing: 8) {
                if hud.freeSpinsLeft > 0 && (rewardedReady || !session.freeSpinNeedsAd) {
                    Button {
                        session.freeSpinWithAd()
                    } label: {
                        VStack(spacing: 1) {
                            HStack(spacing: 3) {
                                if session.freeSpinNeedsAd { ArtImage("ic_ad", size: 16) }
                                Text("무료").font(.display(15))
                            }
                            Text("\(hud.freeSpinsLeft)회").font(.game(11))
                        }
                        .frame(width: 70, height: 72)
                        .foregroundStyle(.white)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.teal))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.ink).offset(y: 4))
                    }
                    .buttonStyle(.plain)
                    .disabled(session.spinning)
                    .accessibilityLabel(Text("무료 스핀"))
                }
                Button {
                    session.spin()
                } label: {
                    VStack(spacing: 0) {
                        Text(session.holdIndex == nil ? "SPIN" : "HOLD SPIN")
                            .font(.display(26))
                        HStack(spacing: 3) {
                            ArtImage("sym_coin", size: 16)
                            Text("\(session.holdIndex == nil ? hud.spinCost : hud.holdCost)").monospacedDigit()
                        }
                        .font(.display(14))
                    }
                    .frame(maxWidth: .infinity, minHeight: 72)
                    .foregroundStyle(canSpin ? Theme.ink : Theme.parchment.opacity(0.6))
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(canSpin ? Theme.brass : Theme.slateLight))
                    .overlay(alignment: .top) {
                        Capsule().fill(.white.opacity(canSpin ? 0.35 : 0.1)).frame(height: 5).padding(.horizontal, 16).padding(.top, 5)
                    }
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous).fill(canSpin ? Theme.brassDark : Theme.slateLip)
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
                            .offset(y: 5)
                    )
                }
                .buttonStyle(.plain)
                .disabled(session.spinning)
                .accessibilityLabel(Text("스핀"))
            }
            if hud.spinBlock == .gridFull {
                Text("칸이 꽉 찼어요 — 합성하거나 판매하세요")
                    .font(.game(12))
                    .foregroundStyle(Theme.danger)
            }
        }
        .padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 16)
        .background(WoodCabinet())
    }

    private var canSpin: Bool {
        let block = session.holdIndex == nil ? session.hud.spinBlock : session.hud.holdBlock
        return block == nil && !session.spinning
    }
}

struct ReelView: View {
    let symbol: String
    let finalSymbol: String
    let spinning: Bool
    let stopDelay: Double
    let spinStart: Date
    let held: Bool
    let sealedSymbol: String?
    let pool: [String]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !spinning)) { context in
            let elapsed = context.date.timeIntervalSince(spinStart)
            let rolling = spinning && !held && elapsed < stopDelay
            let shown = rolling ? pool[Int(elapsed * 22) % pool.count] : (spinning ? finalSymbol : symbol)
            // 릴이 멈추는 순간 심볼이 툭 튀어 오른다
            let since = elapsed - stopDelay
            let bounce: CGFloat = (spinning && !held && since >= 0 && since < 0.25) ? 1 + 0.2 * sin(CGFloat(since / 0.25) * .pi) : 1
            SymbolView(symbolId: shown, size: 76, sealed: !rolling && shown == sealedSymbol)
                .scaleEffect(bounce)
                .blur(radius: rolling ? 1.5 : 0)
                .offset(y: rolling ? CGFloat((elapsed * 22).truncatingRemainder(dividingBy: 1)) * 14 - 7 : 0)
                .frame(maxWidth: .infinity, minHeight: 100)
                .background(Theme.parchment)
                // 위아래 안쪽 그림자 (둥근 릴 느낌)
                .overlay(alignment: .top) { Theme.parchmentShade.frame(height: 9) }
                .overlay(alignment: .bottom) { Theme.parchmentShade.frame(height: 9) }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Theme.ink, lineWidth: 3)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(Theme.brass, lineWidth: held ? 4 : 0)
                        .padding(-4)
                )
        }
        .accessibilityLabel(Text(symbol))
    }
}

struct GoldLabel: View {
    let gold: Int
    var body: some View {
        CurrencyPill(icon: "sym_coin", amount: gold, tint: Theme.brass)
            .animation(.easeOut(duration: 0.2), value: gold)
        .accessibilityLabel(Text("골드 \(gold)"))
    }
}

/// 천장 게이지: 가득 차면 다음 스핀 3개 일치 확정
struct PityGauge: View {
    let progress: Double
    let left: Int

    var body: some View {
        HStack(spacing: 6) {
            Text(progress >= 1 ? String(localized: "확정!") : String(localized: "천장 \(left)"))
                .font(.display(13))
                .foregroundStyle(progress >= 1 ? Theme.brass : Theme.parchment.opacity(0.85))
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.ink.opacity(0.7)).frame(width: 96, height: 12)
                Capsule().fill(progress >= 1 ? Theme.brass : Theme.teal)
                    .frame(width: max(6, 92 * progress), height: 8)
                    .padding(.leading, 2)
                    .animation(.easeOut, value: progress)
                Capsule().strokeBorder(Theme.ink, lineWidth: 2).frame(width: 96, height: 12)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("천장까지 \(left)회"))
    }
}

/// 슬롯머신 몸체: 나무판 + 황동 테두리 + 리벳
struct WoodCabinet: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        ZStack {
            shape.fill(Theme.ink).offset(y: 5)
            shape.fill(Color(hex: 0xB5733F))
            // 나뭇결
            Canvas { context, size in
                for index in 0..<7 {
                    let y = size.height * (CGFloat(index) + 0.5) / 7
                    var line = Path()
                    line.move(to: CGPoint(x: 18, y: y))
                    line.addCurve(to: CGPoint(x: size.width - 18, y: y + 3),
                                  control1: CGPoint(x: size.width * 0.35, y: y - 4),
                                  control2: CGPoint(x: size.width * 0.65, y: y + 6))
                    context.stroke(line, with: .color(Color(hex: 0x7E4A25).opacity(0.35)), lineWidth: 2)
                }
            }
            shape.inset(by: 6).strokeBorder(Theme.brass, lineWidth: 3)
            shape.strokeBorder(Theme.ink, lineWidth: 3.5)
            // 리벳
            GeometryReader { proxy in
                ForEach(0..<4, id: \.self) { index in
                    Circle().fill(Theme.brass)
                        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2))
                        .frame(width: 9, height: 9)
                        .position(x: index % 2 == 0 ? 13 : proxy.size.width - 13,
                                  y: index < 2 ? 13 : proxy.size.height - 13)
                }
            }
        }
    }
}
