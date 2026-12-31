import SlotDefenseCore
import SwiftUI

struct ResultView: View {
    @EnvironmentObject private var app: AppState
    @ObservedObject private var ads = AdManager.shared
    @State var outcome: BattleOutcome
    let session: BattleSession
    @State private var shownStars = 0

    init(outcome: BattleOutcome, session: BattleSession) {
        _outcome = State(initialValue: outcome)
        self.session = session
    }

    var body: some View {
        ZStack {
            Theme.nightDeep.opacity(0.82).ignoresSafeArea()
            VStack(spacing: 14) {
                Text(title)
                    .font(.display(36))
                    .foregroundStyle(outcome.victory ? Theme.brass : Theme.parchment)
                    .inkOutline(2)
                if case .campaign = outcome.mode {
                    HStack(spacing: 10) {
                        ForEach(0..<3, id: \.self) { index in
                            ArtImage(index < shownStars ? "ic_star" : "ic_star_empty", size: index == 1 ? 64 : 52)
                                .scaleEffect(index < shownStars ? 1 : 0.85)
                                .offset(y: index == 1 ? -8 : 0)
                        }
                    }
                    .onAppear { animateStars() }
                } else {
                    Text(outcome.mode == .bossRush ? String(localized: "보스 \(outcome.stats.wavesCleared)마리 처치")
                         : String(localized: "웨이브 \(outcome.stats.wavesCleared) 돌파"))
                        .font(.display(24)).foregroundStyle(Theme.parchment)
                    if outcome.reward.newBest {
                        HStack(spacing: 6) {
                            ArtImage("ic_crown", size: 24)
                            Text("최고 기록!").font(.display(17)).foregroundStyle(Theme.brass)
                        }
                    }
                }
                VStack(spacing: 6) {
                    StatRow(label: String(localized: "처치"), value: "\(outcome.stats.kills)")
                    StatRow(label: String(localized: "스핀"), value: "\(outcome.stats.spins)")
                    StatRow(label: String(localized: "합성"), value: "\(outcome.stats.merges)")
                    StatRow(label: String(localized: "최대 필드 적"), value: "\(Int(outcome.stats.maxFieldRatio * 100))%")
                    StatRow(label: String(localized: "시간"), value: timeText)
                }
                .padding(12)
                .parchment()
                BattleRecordChips(stats: outcome.stats)
                if outcome.reward.gems > 0 {
                    HStack(spacing: 6) {
                        ArtImage("ic_gem", size: 34)
                        Text("+\(outcome.doubled ? outcome.reward.gems * 2 : outcome.reward.gems)")
                            .font(.display(28))
                            .foregroundStyle(Theme.parchment)
                            .inkOutline(1.4)
                            .contentTransition(.numericText())
                    }
                }
                if let mythic = outcome.reward.mythicUnlocked, let def = app.data.unit(mythic) {
                    HStack(spacing: 8) {
                        ArtImage(ArtName.unit(def.id), size: 40)
                        Text("신화 유닛 해금: \(def.localizedName)")
                            .font(.display(16)).foregroundStyle(Theme.grade(5)).inkOutline(1)
                    }
                }
                if !outcome.reward.eventMilestones.isEmpty {
                    HStack(spacing: 6) {
                        ArtImage("ic_blessing", size: 26)
                        Text("이벤트 보상 달성! \(outcome.reward.eventMilestones.map { String(localized: "\($0)웨이브") }.joined(separator: ", "))")
                            .font(.display(15)).foregroundStyle(Theme.brass)
                    }
                }
                ForEach(outcome.reward.eventSkins, id: \.self) { id in
                    if let skin = app.data.skin(id) {
                        HStack(spacing: 8) {
                            ArtImage(ArtName.skin(skin.id), size: 40)
                            Text("한정 스킨 획득! \(skin.localizedName)")
                                .font(.display(16)).foregroundStyle(Theme.brass).inkOutline(1)
                        }
                    }
                }
                if outcome.reward.endlessUnlocked {
                    HStack(spacing: 6) {
                        ArtImage("ic_endless", size: 28)
                        Text("무한 모드 해금!").font(.display(16)).foregroundStyle(Theme.brass)
                    }
                }
                if outcome.reward.gems > 0 && !outcome.doubled && ads.isRewardedReady {
                    Button {
                        ads.showRewarded { earned in
                            if earned {
                                var updated = outcome
                                app.doubleReward(&updated)
                                withAnimation { outcome = updated }
                            }
                        }
                    } label: {
                        HStack(spacing: 8) { ArtImage("ic_ad", size: 24); Text("광고 보고 보석 2배") }
                    }
                    .buttonStyle(GameButtonStyle(color: Theme.teal, textColor: .white))
                }
                buttons
            }
            .padding(22)
            .frame(maxWidth: 340)
            .panel()
            .padding(20)
        }
    }

    private var title: String {
        switch outcome.mode {
        case .campaign: return outcome.victory ? String(localized: "승리!") : String(localized: "패배")
        case .endless: return String(localized: "무한 모드 종료")
        case .daily: return String(localized: "데일리 챌린지 종료")
        case .event: return String(localized: "주간 이벤트 종료")
        case .bossRush: return String(localized: "보스 러시 종료")
        }
    }

    private var timeText: String {
        let seconds = Int(outcome.time)
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    @ViewBuilder
    private var buttons: some View {
        VStack(spacing: 8) {
            if case .campaign(let chapter, let stage) = outcome.mode {
                if outcome.victory, let next = nextStage(chapter, stage), app.progression.isUnlocked(next.0, next.1) {
                    Button("다음 스테이지 \(next.0)-\(next.1)") {
                        leave { app.startCampaign(chapter: next.0, stage: next.1) }
                    }
                    .buttonStyle(GameButtonStyle())
                }
                Button(outcome.victory ? String(localized: "다시 하기") : String(localized: "다시 도전")) {
                    leave { app.startCampaign(chapter: chapter, stage: stage) }
                }
                .buttonStyle(GameButtonStyle(color: outcome.victory ? Theme.slateLight : Theme.brass,
                                             textColor: outcome.victory ? Theme.parchment : Theme.ink))
                if !outcome.victory {
                    Button("강화하러 가기") { leave { app.go(.upgrade) } }
                        .buttonStyle(GameButtonStyle(color: Theme.teal, textColor: .white, fontSize: 17))
                }
            }
            if outcome.victory || outcome.reward.newBest || outcome.stats.wavesCleared >= 10 {
                ShareResultButton(outcome: outcome, title: shareTitle, units: shareUnits)
            }
            Button("로비로") {
                leave {
                    if case .campaign = outcome.mode { app.go(.stageMap) } else { app.go(.lobby) }
                }
            }
            .buttonStyle(GameButtonStyle(color: Theme.slateLight, textColor: Theme.parchment, fontSize: 16))
        }
    }

    private var shareTitle: String {
        switch outcome.mode {
        case .campaign(let chapter, let stage): return "\(chapter)-\(stage) · \(app.data.chapter(chapter).localizedName)"
        case .endless: return String(localized: "무한 모드")
        case .daily: return String(localized: "데일리 챌린지")
        case .event(let week): return app.data.events.event(week: week)?.localizedName ?? String(localized: "주간 이벤트")
        case .bossRush: return String(localized: "보스 러시")
        }
    }

    /// 공유 카드에 그릴 유닛: 필드에서 등급 높은 순
    private var shareUnits: [String] {
        let units = session.battle.grid.units.map(\.unit).sorted { $0.grade > $1.grade }
        var seen: [String] = []
        for unit in units where !seen.contains(unit.unitId) { seen.append(unit.unitId) }
        return seen.isEmpty ? ["sword", "archer", "mage"] : seen
    }

    private func nextStage(_ chapter: Int, _ stage: Int) -> (Int, Int)? {
        if stage < app.data.stagesPerChapter { return (chapter, stage + 1) }
        if chapter < app.data.chapterCount { return (chapter + 1, 1) }
        return nil
    }

    private func leave(_ next: @escaping () -> Void) {
        app.leaveResult(then: next)
    }

    private func animateStars() {
        for index in 0..<outcome.stars {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3 + Double(index) * 0.35) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { shownStars = index + 1 }
                AudioManager.shared.play(.coin)
                Haptics.impact()
            }
        }
    }
}

struct StatRow: View {
    let label: String
    let value: String
    var body: some View {
        HStack {
            Text(label).font(.game(15)).foregroundStyle(Theme.ink.opacity(0.65))
            Spacer()
            Text(value).font(.display(16)).monospacedDigit().foregroundStyle(Theme.ink)
        }
    }
}
