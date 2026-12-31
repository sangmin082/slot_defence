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
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3.5))
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.ink).offset(y: 4))
                        .overlay {
                            if session.hud.isFever { FeverGlow().transition(.opacity) }
                        }
                        .animation(.easeOut(duration: 0.3), value: session.hud.isFever)
                }
                if let banner = session.banner {
                    HStack(spacing: 8) {
                        if let icon = session.bannerIcon { ArtImage(icon, size: 30) }
                        Text(banner).font(.display(19))
                    }
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(Capsule().fill(Theme.brass))
                    .background(Capsule().fill(Theme.ink).offset(y: 3))
                    .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 10)
                        .transition(.scale.combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
            .padding(.horizontal, 8)
            Spacer(minLength: 0)
            SelectionBar(session: session) { def, grade in
                session.paused = true
                withAnimation(.spring(response: 0.3)) { info = (def, grade) }
            }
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
            if !session.blessingOffer.isEmpty && session.outcome == nil {
                BlessingPicker(wave: max(1, session.hud.wave - 1), offer: session.blessingOffer) { blessing in
                    session.chooseBlessing(blessing)
                }
                .transition(.opacity)
            }
        }
        .overlay {
            if let info {
                UnitInfoCard(def: info.def, grade: info.grade) {
                    withAnimation(.easeOut(duration: 0.15)) { self.info = nil }
                    session.paused = false
                }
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
    /// 열려 있는 유닛 정보 카드 (열려 있는 동안 전투 일시정지)
    @State private var info: (def: UnitDef, grade: Int)?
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
                IconButton(icon: "ic_pause", size: 38, action: pause)
                    .accessibilityLabel(Text("일시정지"))
                VStack(alignment: .leading, spacing: 0) {
                    Text(stageTitle).font(.game(13)).foregroundStyle(Theme.parchment.opacity(0.7))
                    if let total = hud.totalWaves {
                        Text("웨이브 \(hud.wave)/\(total)").font(.display(19)).foregroundStyle(Theme.parchment)
                    } else {
                        Text("웨이브 \(hud.wave)").font(.display(19)).foregroundStyle(Theme.parchment)
                    }
                }
                Spacer()
                if let timer = hud.finalTimer {
                    HStack(spacing: 4) {
                        ArtImage("ic_timer", size: 20)
                        Text("\(timer)").font(.display(18)).monospacedDigit()
                    }
                    .foregroundStyle(timer <= 10 ? Theme.danger : Theme.parchment)
                } else {
                    HStack(spacing: 4) {
                        ArtImage("ic_timer", size: 18)
                        Text("\(hud.waveTimer)").font(.display(15)).monospacedDigit()
                    }
                    .foregroundStyle(Theme.parchment.opacity(0.8))
                }
                Button {
                    session.speed = session.speed >= 2 ? 1 : 2
                    AppState.shared.updateSettings { $0.battleSpeed = session.speed }
                    Haptics.tap()
                } label: {
                    Text(session.speed >= 2 ? "x2" : "x1")
                        .font(.display(16))
                        .frame(width: 46, height: 34)
                        .background(Capsule().fill(session.speed >= 2 ? Theme.brass : Theme.slateLight))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
                        .foregroundStyle(session.speed >= 2 ? Theme.ink : Theme.parchment)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("배속"))
            }
            EnemyCounter(count: hud.fieldCount, limit: hud.limit)
            HStack(spacing: 8) {
                FeverBar(ratio: hud.fever, active: hud.isFever)
                if !hud.synergies.isEmpty {
                    SynergyChips(chips: hud.synergies)
                }
            }
            .frame(height: 22)
        }
        .padding(.horizontal, 12)
    }

    private var stageTitle: String {
        switch session.config.stage.mode {
        case .campaign(let chapter, let stage):
            let name = AppState.shared.data.chapter(chapter).localizedName
            return "\(chapter)-\(stage) · \(name)"
        case .endless: return String(localized: "무한 모드")
        case .daily: return String(localized: "데일리 챌린지")
        case .event(let week):
            return AppState.shared.data.events.event(week: week)?.localizedName ?? String(localized: "주간 이벤트")
        case .bossRush: return String(localized: "보스 러시")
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
            ArtImage("ic_enemy", size: 22)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.nightDeep)
                    Capsule().fill(color).frame(width: max(8, (proxy.size.width - 4) * ratio))
                        .padding(.leading, 2)
                        .animation(.easeOut(duration: 0.2), value: ratio)
                    // 별 기준선 (25%, 50%)
                    Rectangle().fill(Theme.parchment.opacity(0.35)).frame(width: 2).offset(x: proxy.size.width * 0.25)
                    Rectangle().fill(Theme.parchment.opacity(0.35)).frame(width: 2).offset(x: proxy.size.width * 0.5)
                    Capsule().strokeBorder(Theme.ink, lineWidth: 2.5)
                }
            }
            .frame(height: 16)
            Text("\(count)/\(limit)")
                .font(.display(15)).monospacedDigit()
                .foregroundStyle(ratio >= 0.8 ? Theme.danger : Theme.parchment)
                .frame(minWidth: 60, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("필드의 적 \(count) / \(limit)"))
    }
}

// MARK: - 선택한 유닛

struct SelectionBar: View {
    @ObservedObject var session: BattleSession
    var showInfo: (UnitDef, Int) -> Void = { _, _ in }

    var body: some View {
        Group {
            if let selected = session.selectedUnit {
                HStack(spacing: 10) {
                    Button { showInfo(selected.def, selected.unit.grade) } label: {
                        ZStack(alignment: .bottomTrailing) {
                            ArtImage(ArtName.unit(selected.def.id), size: 40)
                            ArtImage("ic_info", size: 18).offset(x: 4, y: 3)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("유닛 정보"))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(selected.def.localizedName) · \(gradeName(selected.unit.grade))")
                            .font(.display(16))
                            .foregroundStyle(Theme.grade(selected.unit.grade))
                            .inkOutline(1)
                        if selected.def.mythic {
                            Text("신화 유닛은 합성할 수 없어요").font(.game(12)).foregroundStyle(Theme.parchment.opacity(0.7))
                        } else {
                            Text("같은 유닛 \(min(3, selected.groupCount))/3 · 끌어서 겹치면 합성")
                                .font(.game(12)).foregroundStyle(Theme.parchment.opacity(0.7))
                        }
                    }
                    Spacer()
                    Button { showInfo(selected.def, selected.unit.grade) } label: {
                        Text("정보").font(.display(15))
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(Capsule().fill(Theme.sky))
                            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                    Button {
                        session.sellSelected()
                    } label: {
                        HStack(spacing: 3) {
                            Text("판매 +\(selected.sellValue)")
                            ArtImage("sym_coin", size: 16)
                        }
                        .font(.display(15))
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Capsule().fill(Theme.crimson))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12).padding(.vertical, 6)
                .panel()
                .padding(.horizontal, 10)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                Text("유닛을 끌어 같은 유닛 위에 놓으면 3개가 합쳐져요")
                    .font(.game(12))
                    .foregroundStyle(Theme.parchment.opacity(0.45))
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
            Theme.nightDeep.opacity(0.75).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("일시정지").font(.display(30)).foregroundStyle(Theme.parchment).inkOutline(1.6)
                Button("계속하기", action: resume).buttonStyle(GameButtonStyle())
                ChosenBlessingsList(blessings: session.battle.chosenBlessings)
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
                .buttonStyle(GameButtonStyle(color: Theme.slateLight, textColor: Theme.parchment, fontSize: 16))
            }
            .padding(24)
            .frame(maxWidth: 320)
            .panel()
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
                .font(.game(15))
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule().fill(on ? Theme.teal : Theme.nightDeep))
                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
                .foregroundStyle(on ? .white : Theme.parchment.opacity(0.5))
        }
        .buttonStyle(.plain)
    }
}

struct DefeatPrompt: View {
    @ObservedObject var session: BattleSession
    let rewardedReady: Bool

    var body: some View {
        ZStack {
            Theme.nightDeep.opacity(0.8).ignoresSafeArea()
            VStack(spacing: 14) {
                ArtImage("fx_explosion", size: 84)
                Text("방어선이 무너졌어요!").font(.display(26)).foregroundStyle(Theme.parchment).inkOutline(1.6)
                Text("광고를 보고 부활하면 적 30마리를 없애고 100 골드를 받아요 (스테이지당 1회)")
                    .font(.game(14)).multilineTextAlignment(.center)
                    .foregroundStyle(Theme.parchment.opacity(0.8))
                if rewardedReady {
                    Button {
                        session.revive()
                    } label: {
                        HStack(spacing: 8) { ArtImage("ic_ad", size: 24); Text("광고 보고 부활") }
                    }
                    .buttonStyle(GameButtonStyle(color: Theme.teal, textColor: .white))
                }
                Button("결과 보기") { session.giveUp() }
                    .buttonStyle(GameButtonStyle(color: Theme.slateLight, textColor: Theme.parchment, fontSize: 16))
            }
            .padding(24)
            .frame(maxWidth: 330)
            .panel()
        }
    }
}

struct StageTip: View {
    let text: String
    let close: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ArtImage("ic_hint", size: 26)
            Text(text).font(.game(14)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(action: close) { ArtImage("ic_close", size: 20) }.buttonStyle(.plain)
        }
        .padding(12)
        .parchment()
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
                        .font(.display(17))
                        .multilineTextAlignment(.center)
                        .padding(12)
                        .parchment()
                    ArtImage("ic_hand", size: 54)
                        .offset(y: bounce ? 10 : 0)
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
