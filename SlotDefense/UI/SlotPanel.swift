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
                                    .font(.system(size: 11, weight: .black, design: .rounded))
                                    .frame(maxWidth: .infinity).padding(.vertical, 5)
                                    .background(Capsule().fill(session.holdIndex == index ? Theme.gold : .white.opacity(0.12)))
                                    .foregroundStyle(session.holdIndex == index ? .black : .white.opacity(0.85))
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
                                if session.freeSpinNeedsAd { Image(systemName: "play.rectangle.fill").font(.system(size: 11)) }
                                Text("무료").font(.system(size: 13, weight: .heavy, design: .rounded))
                            }
                            Text("\(hud.freeSpinsLeft)회").font(.system(size: 10, weight: .bold))
                        }
                        .frame(width: 64, height: 56)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.good.opacity(0.85)))
                        .foregroundStyle(.white)
                    }
                    .disabled(session.spinning)
                    .accessibilityLabel(Text("무료 스핀"))
                }
                Button {
                    session.spin()
                } label: {
                    VStack(spacing: 0) {
                        Text(session.holdIndex == nil ? "SPIN" : "HOLD SPIN")
                            .font(.system(size: 22, weight: .black, design: .rounded))
                        HStack(spacing: 3) {
                            Text("🪙")
                            Text("\(session.holdIndex == nil ? hud.spinCost : hud.holdCost)").monospacedDigit()
                        }
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                    }
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(LinearGradient(colors: canSpin ? [Color(red: 1, green: 0.8, blue: 0.3), Color(red: 0.93, green: 0.55, blue: 0.1)]
                                                 : [Color.gray.opacity(0.6), Color.gray.opacity(0.4)],
                                                 startPoint: .top, endPoint: .bottom))
                    )
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.5), lineWidth: 1.5))
                    .foregroundStyle(canSpin ? Color.black : Color.white.opacity(0.8))
                    .shadow(color: canSpin ? Theme.gold.opacity(0.6) : .clear, radius: 8, y: 3)
                }
                .disabled(session.spinning)
                .accessibilityLabel(Text("스핀"))
            }
            if hud.spinBlock == .gridFull {
                Text("칸이 꽉 찼어요 — 합성하거나 판매하세요")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.danger)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.32, green: 0.16, blue: 0.42), Color(red: 0.18, green: 0.09, blue: 0.28)],
                                     startPoint: .top, endPoint: .bottom))
        )
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.gold.opacity(0.55), lineWidth: 2))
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
            SymbolView(symbolId: shown, size: 50, sealed: !rolling && shown == sealedSymbol)
                .blur(radius: rolling ? 1.5 : 0)
                .offset(y: rolling ? CGFloat((elapsed * 22).truncatingRemainder(dividingBy: 1)) * 14 - 7 : 0)
                .frame(maxWidth: .infinity, minHeight: 66)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(LinearGradient(colors: [Color.white.opacity(0.95), Color(red: 0.85, green: 0.82, blue: 0.92)],
                                             startPoint: .top, endPoint: .bottom))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(held ? Theme.gold : Color.black.opacity(0.25), lineWidth: held ? 3 : 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .accessibilityLabel(Text(symbol))
    }
}

struct GoldLabel: View {
    let gold: Int
    var body: some View {
        HStack(spacing: 4) {
            Text("🪙")
            Text("\(gold)").font(.system(size: 18, weight: .black, design: .rounded)).monospacedDigit()
                .contentTransition(.numericText())
                .animation(.easeOut(duration: 0.2), value: gold)
        }
        .foregroundStyle(Theme.gold)
        .padding(.horizontal, 10).padding(.vertical, 4)
        .background(Capsule().fill(.black.opacity(0.35)))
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
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundStyle(progress >= 1 ? Theme.gold : .white.opacity(0.75))
            ZStack(alignment: .leading) {
                Capsule().fill(.black.opacity(0.4)).frame(width: 90, height: 8)
                Capsule().fill(LinearGradient(colors: [Color.purple, Theme.gold], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(4, 90 * progress), height: 8)
                    .animation(.easeOut, value: progress)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("천장까지 \(left)회"))
    }
}
