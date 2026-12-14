import SlotDefenseCore
import SpriteKit
import SwiftUI

struct BattleView: View {
    @EnvironmentObject private var app: AppState
    @StateObject private var session: BattleSession
    @State private var scene: BattleScene?
    @ObservedObject private var ads = AdManager.shared

    init(config: BattleConfig) {
        _session = StateObject(wrappedValue: BattleSession(config: config, app: AppState.shared))
    }

    var body: some View {
        VStack(spacing: 6) {
            TopHUD(session: session)
            ZStack(alignment: .top) {
                if let scene {
                    SpriteView(scene: scene, preferredFramesPerSecond: 60, options: [.ignoresSiblingOrder])
                        .aspectRatio(CGFloat(app.data.rules.fieldWidth / app.data.rules.fieldHeight), contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.15), lineWidth: 1))
                }
                if let banner = session.banner {
                    Text(banner)
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Capsule().fill(.black.opacity(0.72)))
                        .foregroundStyle(Theme.gold)
                        .padding(.top, 10)
                        .transition(.scale.combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
            .padding(.horizontal, 8)
            Spacer(minLength: 0)
            SelectionBar(session: session)
            SlotPanel(session: session, rewardedReady: ads.isRewardedReady)
                .padding(.horizontal, 10)
                .padding(.bottom, 4)
        }
        .padding(.top, 6)
        .overlay {
            if session.tutorial != .none && session.tutorial != .done {
                TutorialOverlay(step: session.tutorial)
            }
        }
        .overlay {
            if session.showDefeatPrompt {
                DefeatPrompt(session: session, rewardedReady: ads.isRewardedReady)
            }
        }
        .overlay {
            if session.paused && session.outcome == nil && !session.showDefeatPrompt && pauseMenuVisible {
                PauseMenu(session: session, resume: { pauseMenuVisible = false; session.paused = false })
            }
        }
        .overlay {
            if let outcome = session.outcome {
                ResultView(outcome: outcome, session: session)
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .overlay(alignment: .top) {
            if let tip = session.stageTip, showTip {
                StageTip(text: tip) { withAnimation { showTip = false } }
                    .padding(.top, 70)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .onAppear {
            if scene == nil { scene = BattleScene.make(session: session) }
            if let demo = session.config.demo { ScreenshotMode.prepare(session: session, demo: demo) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { withAnimation { showTip = false } }
        }
        .onChange(of: session.paused) { _, paused in
            scene?.isPaused = paused
        }
        .environment(\.pauseAction, { pauseMenuVisible = true; session.paused = true })
    }

    @State private var pauseMenuVisible = false
    @State private var showTip = true
}

private struct PauseActionKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var pauseAction: () -> Void {
        get { self[PauseActionKey.self] }
        set { self[PauseActionKey.self] = newValue }
    }
}

// MARK: - 상단 HUD

struct TopHUD: View {
    @ObservedObject var session: BattleSession
    @Environment(\.pauseAction) private var pause

    var body: some View {
        let hud = session.hud
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Button(action: pause) {
                    Image(systemName: "pause.fill").font(.system(size: 15, weight: .bold))
                        .frame(width: 36, height: 36).background(Circle().fill(.white.opacity(0.14)))
                }
                .accessibilityLabel(Text("일시정지"))
                VStack(alignment: .leading, spacing: 0) {
                    Text(stageTitle).font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(.white.opacity(0.7))
                    if let total = hud.totalWaves {
                        Text("웨이브 \(hud.wave)/\(total)").font(.system(size: 16, weight: .heavy, design: .rounded))
                    } else {
                        Text("웨이브 \(hud.wave)").font(.system(size: 16, weight: .heavy, design: .rounded))
                    }
                }
                Spacer()
                if let timer = hud.finalTimer {
                    Label("\(timer)", systemImage: "timer")
                        .font(.system(size: 15, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(timer <= 10 ? Theme.danger : .white)
                } else {
                    Label("\(hud.waveTimer)", systemImage: "hourglass")
                        .font(.system(size: 13, weight: .bold, design: .rounded)).monospacedDigit()
                        .foregroundStyle(.white.opacity(0.7))
                }
                Button {
                    session.speed = session.speed >= 2 ? 1 : 2
                    AppState.shared.updateSettings { $0.battleSpeed = session.speed }
                    Haptics.tap()
                } label: {
                    Text(session.speed >= 2 ? "x2" : "x1")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .frame(width: 40, height: 32)
                        .background(Capsule().fill(session.speed >= 2 ? Theme.gold.opacity(0.85) : .white.opacity(0.14)))
                        .foregroundStyle(session.speed >= 2 ? .black : .white)
                }
                .accessibilityLabel(Text("배속"))
            }
            EnemyCounter(count: hud.fieldCount, limit: hud.limit)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
    }

    private var stageTitle: String {
        switch session.config.stage.mode {
        case .campaign(let chapter, let stage):
            let name = AppState.shared.data.chapter(chapter).localizedName
            return "\(chapter)-\(stage) · \(name)"
        case .endless: return String(localized: "무한 모드")
        case .daily: return String(localized: "데일리 챌린지")
        }
    }
}

struct EnemyCounter: View {
    let count: Int
    let limit: Int

    var body: some View {
        let ratio = min(1, Double(count) / Double(max(1, limit)))
        let color: Color = ratio < 0.5 ? Theme.good : ratio < 0.8 ? Theme.gold : Theme.danger
        HStack(spacing: 8) {
            Text("👾").font(.system(size: 14))
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(.black.opacity(0.4))
                    Capsule().fill(color.gradient).frame(width: max(6, proxy.size.width * ratio))
                        .animation(.easeOut(duration: 0.2), value: ratio)
                    // 별 기준선 (25%, 50%)
                    Rectangle().fill(.white.opacity(0.35)).frame(width: 1.5).offset(x: proxy.size.width * 0.25)
                    Rectangle().fill(.white.opacity(0.35)).frame(width: 1.5).offset(x: proxy.size.width * 0.5)
                }
            }
            .frame(height: 12)
            Text("\(count)/\(limit)")
                .font(.system(size: 13, weight: .heavy, design: .rounded)).monospacedDigit()
                .foregroundStyle(ratio >= 0.8 ? Theme.danger : .white)
                .frame(minWidth: 60, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("필드의 적 \(count) / \(limit)"))
    }
}

// MARK: - 선택한 유닛

struct SelectionBar: View {
    @ObservedObject var session: BattleSession

    var body: some View {
        Group {
            if let selected = session.selectedUnit {
                HStack(spacing: 10) {
                    Text(selected.def.emoji).font(.system(size: 24))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(selected.def.localizedName) · \(gradeName(selected.unit.grade))")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.grade(selected.unit.grade))
                        if selected.def.mythic {
                            Text("신화 유닛은 합성할 수 없어요").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
                        } else {
                            Text("같은 유닛 \(min(3, selected.groupCount))/3 · 끌어서 겹치면 합성")
                                .font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
                        }
                    }
                    Spacer()
                    Button {
                        session.sellSelected()
                    } label: {
                        Text("판매 +\(selected.sellValue)")
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(Capsule().fill(Theme.danger.opacity(0.85)))
                            .foregroundStyle(.white)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 6)
                .panel()
                .padding(.horizontal, 10)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                Text("유닛을 끌어 같은 유닛 위에 놓으면 3개가 합쳐져요")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.5))
                    .frame(height: 20)
            }
        }
        .frame(minHeight: 48)
        .animation(.easeOut(duration: 0.15), value: session.selectedCell)
    }
}

// MARK: - 일시정지 / 패배 / 팁

struct PauseMenu: View {
    @EnvironmentObject private var app: AppState
    @ObservedObject var session: BattleSession
    let resume: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("일시정지").font(.system(size: 26, weight: .black, design: .rounded))
                Button("계속하기", action: resume).buttonStyle(GameButtonStyle())
                HStack(spacing: 10) {
                    ToggleChip(title: String(localized: "효과음"), on: app.save.settings.sound) {
                        app.updateSettings { $0.sound.toggle() }
                    }
                    ToggleChip(title: String(localized: "음악"), on: app.save.settings.music) {
                        app.updateSettings { $0.music.toggle() }
                    }
                    ToggleChip(title: String(localized: "진동"), on: app.save.settings.haptics) {
                        app.updateSettings { $0.haptics.toggle() }
                    }
                }
                Button(isScoreMode ? String(localized: "여기서 끝내기") : String(localized: "포기하고 나가기")) {
                    session.forfeit()
                }
                .buttonStyle(GameButtonStyle(color: Theme.panelLight, textColor: .white))
            }
            .padding(24)
            .frame(maxWidth: 320)
            .panel()
            .foregroundStyle(.white)
        }
    }

    private var isScoreMode: Bool {
        if case .campaign = session.config.stage.mode { return false }
        return true
    }
}

struct ToggleChip: View {
    let title: String
    let on: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Capsule().fill(on ? Theme.good.opacity(0.8) : .white.opacity(0.12)))
                .foregroundStyle(.white)
        }
    }
}

struct DefeatPrompt: View {
    @ObservedObject var session: BattleSession
    let rewardedReady: Bool

    var body: some View {
        ZStack {
            Color.black.opacity(0.65).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("💥").font(.system(size: 54))
                Text("방어선이 무너졌어요!").font(.system(size: 24, weight: .black, design: .rounded))
                Text("광고를 보고 부활하면 적 30마리를 없애고 100 골드를 받아요 (스테이지당 1회)")
                    .font(.system(size: 14, weight: .semibold)).multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.8))
                if rewardedReady {
                    Button {
                        session.revive()
                    } label: {
                        Label("광고 보고 부활", systemImage: "play.rectangle.fill")
                    }
                    .buttonStyle(GameButtonStyle(color: Theme.good))
                }
                Button("결과 보기") { session.giveUp() }
                    .buttonStyle(GameButtonStyle(color: Theme.panelLight, textColor: .white))
            }
            .padding(24)
            .frame(maxWidth: 330)
            .panel()
            .foregroundStyle(.white)
        }
    }
}

struct StageTip: View {
    let text: String
    let close: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("💡")
            Text(text).font(.system(size: 13, weight: .semibold, design: .rounded)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(action: close) { Image(systemName: "xmark").font(.system(size: 12, weight: .bold)) }
        }
        .foregroundStyle(.white)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(red: 0.2, green: 0.15, blue: 0.4).opacity(0.95)))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.gold.opacity(0.6), lineWidth: 1))
        .padding(.horizontal, 16)
    }
}

/// 스테이지 1 튜토리얼: 단계별 손가락 안내
struct TutorialOverlay: View {
    let step: TutorialStep
    @State private var bounce = false

    var body: some View {
        GeometryReader { proxy in
            let (text, point) = content(size: proxy.size)
            ZStack {
                VStack(spacing: 6) {
                    Text(text)
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .multilineTextAlignment(.center)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12).fill(.black.opacity(0.8)))
                        .foregroundStyle(.white)
                    Text("👆").font(.system(size: 40))
                        .offset(y: bounce ? -10 : 0)
                }
                .position(point)
            }
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.6).repeatForever()) { bounce = true }
            }
        }
    }

    private func content(size: CGSize) -> (String, CGPoint) {
        switch step {
        case .spin:
            return (String(localized: "SPIN 을 눌러 유닛을 소환하세요!"), CGPoint(x: size.width / 2, y: size.height - 150))
        case .tripleInfo:
            return (String(localized: "3개 일치! 같은 심볼 3개면 한 등급 높은 유닛이 나와요"), CGPoint(x: size.width / 2, y: size.height * 0.45))
        case .merge:
            return (String(localized: "같은 유닛·같은 등급 3개를 모아 보세요. 계속 SPIN!"), CGPoint(x: size.width / 2, y: size.height - 150))
        case .drag:
            return (String(localized: "반짝이는 유닛을 끌어서 같은 유닛 위에 놓으면 합성!"), CGPoint(x: size.width / 2, y: size.height * 0.42))
        default:
            return ("", .zero)
        }
    }
}
