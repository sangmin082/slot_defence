import SlotDefenseCore
import SwiftUI

// MARK: - 주간 이벤트

/// 로비의 이번 주 이벤트 카드
struct EventCard: View {
    @EnvironmentObject private var app: AppState
    let action: () -> Void

    var body: some View {
        let unlocked = app.progression.isEventUnlocked
        if let event = app.currentEvent {
            let state = app.progression.weeklyState(week: app.currentWeek)
            Button(action: action) {
                HStack(spacing: 10) {
                    ArtImage(event.icon, size: 44)
                        .opacity(unlocked ? 1 : 0.4)
                        .overlay(alignment: .bottomTrailing) {
                            if !unlocked { ArtImage("ic_lock", size: 20) }
                        }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(event.isLimited ? String(localized: "한정 이벤트") : String(localized: "주간 이벤트")).font(.game(12))
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .background(Capsule().fill(event.isLimited ? Theme.brass : Theme.crimson))
                                .foregroundStyle(.white)
                            Text(daysLeftText(event)).font(.game(12)).foregroundStyle(Theme.parchment.opacity(0.7))
                        }
                        Text(event.localizedName).font(.display(19)).foregroundStyle(Theme.brass)
                        Text(unlocked ? subtitle(state, event) : String(localized: "챕터 1 클리어 시 해금"))
                            .font(.game(12)).foregroundStyle(Theme.parchment.opacity(0.75))
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    Spacer(minLength: 0)
                    ArtImage("ic_play", size: 22).opacity(unlocked ? 1 : 0.3)
                }
                .padding(.horizontal, 12).padding(.vertical, 9)
                .panel(fill: Theme.slateLight)
            }
            .buttonStyle(PressScaleStyle())
            .disabled(!unlocked)
        }
    }

    private func subtitle(_ state: WeeklyEventState, _ event: EventDef) -> String {
        let next = event.milestones.first { !state.claimed.contains($0.wave) }
        if let next {
            return String(localized: "최고 \(state.bestWave)웨이브 · 다음 보상 \(next.wave)웨이브 +\(next.gems)")
        }
        return String(localized: "최고 \(state.bestWave)웨이브 · 이번 주 보상 완료!")
    }

    private func daysLeftText(_ event: EventDef) -> String {
        let end = app.data.events.endDate(of: event, after: Date())
        let hours = max(0, Int(end.timeIntervalSinceNow / 3600))
        return hours >= 24 ? String(localized: "\(hours / 24)일 남음") : String(localized: "\(max(1, hours))시간 남음")
    }
}

/// 이벤트 설명과 마일스톤, 시작 버튼
struct EventSheet: View {
    @EnvironmentObject private var app: AppState
    let event: EventDef
    let onClose: () -> Void

    var body: some View {
        let state = app.progression.weeklyState(week: app.currentWeek)
        ZStack {
            Theme.nightDeep.opacity(0.8).ignoresSafeArea().onTapGesture(perform: onClose)
            VStack(spacing: 12) {
                ArtImage(event.icon, size: 72)
                Text(event.localizedName).font(.display(28)).foregroundStyle(Theme.brass).inkOutline(1.6)
                Text(event.localizedDesc).font(.game(15)).foregroundStyle(Theme.parchment)
                    .multilineTextAlignment(.center)
                VStack(spacing: 6) {
                    ForEach(event.milestones, id: \.wave) { milestone in
                        let done = state.claimed.contains(milestone.wave)
                        HStack {
                            ArtImage(done ? "ic_check" : "ic_star_empty", size: 22)
                            Text("\(milestone.wave)웨이브 돌파").font(.game(15))
                            Spacer()
                            if let skinId = milestone.skin, let skin = app.data.skin(skinId) {
                                ArtImage(ArtName.skin(skin.id), size: 26)
                                Text(skin.localizedName).font(.game(12)).lineLimit(1).minimumScaleFactor(0.6)
                            }
                            ArtImage("ic_gem", size: 20)
                            Text("+\(milestone.gems)").font(.display(16))
                        }
                        .foregroundStyle(Theme.ink.opacity(done ? 0.45 : 1))
                    }
                }
                .padding(12)
                .parchment()
                Text("이번 주 최고 기록: \(state.bestWave)웨이브").font(.game(13))
                    .foregroundStyle(Theme.parchment.opacity(0.7))
                Button {
                    onClose()
                    app.startEvent()
                } label: {
                    HStack(spacing: 8) { ArtImage("ic_play", size: 24); Text("도전하기") }
                }
                .buttonStyle(GameButtonStyle())
                HStack(spacing: 8) {
                    Button {
                        GameCenterManager.shared.showLeaderboards(.event)
                    } label: {
                        HStack(spacing: 6) {
                            ArtImage("ic_ranking", size: 20)
                            Text("이번 주 순위").lineLimit(1).minimumScaleFactor(0.6)
                        }
                    }
                    .buttonStyle(GameButtonStyle(color: Theme.teal, textColor: .white, fontSize: 16))
                    Button("닫기", action: onClose)
                        .buttonStyle(GameButtonStyle(color: Theme.slateLight, textColor: Theme.parchment, fontSize: 16))
                }
            }
            .padding(22)
            .frame(maxWidth: 340)
            .panel()
            .padding(20)
        }
    }
}

// MARK: - 오늘의 시드 (데일리 챌린지)

/// 데일리 설명: 모든 플레이어가 같은 슬롯 결과로 겨룬다
struct DailySheet: View {
    @EnvironmentObject private var app: AppState
    let playable: Bool
    let subtitle: String
    let onPlay: () -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Theme.nightDeep.opacity(0.8).ignoresSafeArea().onTapGesture(perform: onClose)
            VStack(spacing: 12) {
                ArtImage("ic_daily", size: 64)
                Text("오늘의 시드").font(.display(28)).foregroundStyle(Theme.brass).inkOutline(1.6)
                Text("오늘은 모든 플레이어가 똑같은 슬롯 결과로 싸워요. 운이 아니라 실력으로 겨뤄 보세요!")
                    .font(.game(15)).foregroundStyle(Theme.parchment).multilineTextAlignment(.center)
                VStack(spacing: 4) {
                    Text("오늘 최고 기록: \(app.progression.save.daily.day == app.today ? app.progression.save.daily.bestWave : 0)웨이브")
                        .font(.display(17))
                    Text(subtitle).font(.game(13)).opacity(0.7)
                }
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity).padding(12)
                .parchment()
                Button(action: onPlay) {
                    HStack(spacing: 8) { ArtImage("ic_play", size: 24); Text("도전하기") }
                }
                .buttonStyle(GameButtonStyle())
                .disabled(!playable)
                .opacity(playable ? 1 : 0.5)
                HStack(spacing: 8) {
                    Button {
                        GameCenterManager.shared.showLeaderboards(.dailySeed)
                    } label: {
                        HStack(spacing: 6) {
                            ArtImage("ic_ranking", size: 20)
                            Text("오늘 순위").lineLimit(1).minimumScaleFactor(0.6)
                        }
                    }
                    .buttonStyle(GameButtonStyle(color: Theme.teal, textColor: .white, fontSize: 16))
                    Button("닫기", action: onClose)
                        .buttonStyle(GameButtonStyle(color: Theme.slateLight, textColor: Theme.parchment, fontSize: 16))
                }
            }
            .padding(22)
            .frame(maxWidth: 340)
            .panel()
            .padding(20)
        }
    }
}

// MARK: - 도감 · 업적

struct CodexView: View {
    @EnvironmentObject private var app: AppState
    @State private var tab = 0
    @State private var info: UnitDef?

    var body: some View {
        VStack(spacing: 10) {
            ScreenHeader(title: String(localized: "도감"), onBack: { app.go(.lobby) },
                         trailing: AnyView(GemLabel(amount: app.progression.save.gems)))
            HStack(spacing: 8) {
                TabChip(title: String(localized: "유닛"), on: tab == 0) { tab = 0 }
                TabChip(title: String(localized: "몬스터"), on: tab == 1) { tab = 1 }
                TabChip(title: String(localized: "업적"), on: tab == 2) { tab = 2 }
            }
            .padding(.horizontal, 16)
            ScrollView {
                switch tab {
                case 0: units
                case 1: enemies
                default: achievements
                }
            }
        }
        .onAppear {
            if let demo = app.demoCodexTab {
                tab = demo
                app.demoCodexTab = nil
            }
        }
        .overlay {
            if let info {
                UnitInfoCard(def: info, grade: 4, showsSkins: true) {
                    withAnimation(.easeOut(duration: 0.15)) { self.info = nil }
                }
            }
        }
    }

    private var columns: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 10), count: 3) }

    private var units: some View {
        VStack(spacing: 8) {
            Text("유닛을 누르면 능력치와 스킨을 볼 수 있어요")
                .font(.game(13)).foregroundStyle(Theme.parchment.opacity(0.55))
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(app.data.units) { unit in
                    let found = app.progression.isUnitDiscovered(unit.id)
                    let best = app.progression.save.codex.unitBestGrade[unit.id] ?? 0
                    Button {
                        guard found else { return }
                        withAnimation(.spring(response: 0.3)) { info = unit }
                    } label: {
                        VStack(spacing: 4) {
                            ArtImage(ArtName.unit(unit.id), size: 58)
                                .colorMultiply(found ? .white : .black)
                                .opacity(found ? 1 : 0.5)
                            Text(found ? unit.localizedName : "???").font(.game(13)).lineLimit(1).minimumScaleFactor(0.7)
                            Text(found ? (best > 0 ? gradeLabel(best) : String(localized: "미소환")) : unlockText(unit))
                                .font(.game(10)).foregroundStyle(found && best > 0 ? Theme.grade(best) : Theme.parchment.opacity(0.5))
                                .lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .foregroundStyle(Theme.parchment)
                        .frame(maxWidth: .infinity, minHeight: 112)
                        .panel(fill: unit.mythic ? Theme.slateLight : Theme.slate)
                    }
                    .buttonStyle(PressScaleStyle())
                }
            }
        }
        .padding(16)
    }

    private var enemies: some View {
        let kills = app.progression.save.codex.enemyKills
        let found = app.progression.discoveredEnemies
        return VStack(spacing: 8) {
            Text("발견 \(found.count) / \(app.data.enemies.count)")
                .font(.display(16)).foregroundStyle(Theme.brass)
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(app.data.enemies) { enemy in
                    let seen = found.contains(enemy.id)
                    VStack(spacing: 3) {
                        ArtImage(ArtName.enemy(enemy.id), size: enemy.boss ? 62 : 52)
                            .colorMultiply(seen ? .white : .black)
                            .opacity(seen ? 1 : 0.45)
                        Text(seen ? enemyTraits(enemy) : "???").font(.game(11))
                            .foregroundStyle(Theme.parchment.opacity(0.8)).lineLimit(2)
                            .multilineTextAlignment(.center).minimumScaleFactor(0.6)
                        if seen {
                            Text("처치 \(kills[enemy.id] ?? 0)").font(.game(10)).foregroundStyle(Theme.parchment.opacity(0.5))
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 112)
                    .padding(.horizontal, 4)
                    .panel(fill: enemy.boss ? Theme.crimsonDark.opacity(0.6) : Theme.slate)
                }
            }
        }
        .padding(16)
    }

    private var achievements: some View {
        let done = Set(app.progression.save.achievements)
        return VStack(spacing: 8) {
            Text("달성 \(done.count) / \(app.data.achievements.count)")
                .font(.display(16)).foregroundStyle(Theme.brass)
            ForEach(app.data.achievements) { achievement in
                let progress = app.progression.achievementProgress(achievement)
                let finished = done.contains(achievement.id)
                HStack(spacing: 10) {
                    ArtImage(achievement.icon, size: 40).opacity(finished ? 1 : 0.45)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(achievement.localizedName).font(.display(15))
                            .foregroundStyle(finished ? Theme.brass : Theme.parchment)
                        Text(achievement.localizedDesc).font(.game(12)).foregroundStyle(Theme.parchment.opacity(0.7))
                        ChunkyBar(progress: progress, color: finished ? Theme.brass : Theme.teal)
                            .frame(height: 8)
                    }
                    Spacer(minLength: 0)
                    if finished { ArtImage("ic_check", size: 24) }
                }
                .padding(10)
                .panel()
            }
            Button {
                GameCenterManager.shared.showAchievements()
            } label: {
                HStack(spacing: 8) { ArtImage("ic_ranking", size: 22); Text("Game Center 업적 보기") }
            }
            .buttonStyle(GameButtonStyle(color: Theme.teal, textColor: .white, fontSize: 16))
        }
        .padding(16)
    }

    private func gradeLabel(_ grade: Int) -> String {
        String(localized: "최고 \(gradeName(grade))")
    }

    private func unlockText(_ unit: UnitDef) -> String {
        guard let chapter = unit.unlockChapter else { return "" }
        return String(localized: "챕터 \(chapter) 보스 처치")
    }

    private func enemyTraits(_ enemy: EnemyDef) -> String {
        var parts: [String] = []
        if enemy.boss { parts.append(String(localized: "보스")) }
        if enemy.flying { parts.append(String(localized: "비행")) }
        if enemy.shieldRatio > 0 { parts.append(String(localized: "방패")) }
        if enemy.splitCount > 0 { parts.append(String(localized: "분열")) }
        if enemy.regenPerSecond > 0 { parts.append(String(localized: "재생")) }
        if enemy.escapeAfterLaps != nil { parts.append(String(localized: "보물")) }
        if enemy.speed >= 80 { parts.append(String(localized: "빠름")) }
        if parts.isEmpty { parts.append(String(localized: "일반")) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - 스킨

/// 유닛 정보 카드 안의 스킨 고르기 (보석으로만 산다)
struct SkinPicker: View {
    @EnvironmentObject private var app: AppState
    let unitId: String

    var body: some View {
        let skins = app.data.skins.filter { $0.unitId == unitId }
        if !skins.isEmpty {
            let equipped = app.progression.save.equippedSkins[unitId]
            VStack(alignment: .leading, spacing: 6) {
                Text("스킨").font(.display(15)).foregroundStyle(Theme.parchment)
                HStack(spacing: 8) {
                    option(name: String(localized: "기본"), art: ArtName.baseUnit(unitId), on: equipped == nil,
                           price: nil) { app.equipSkin(nil, unitId: unitId) }
                    ForEach(skins) { skin in
                        let owned = app.progression.ownsSkin(skin.id)
                        if skin.pack != nil && !owned {
                            option(name: skin.localizedName, art: ArtName.skin(skin.id), on: false, price: nil,
                                   note: String(localized: "스킨 팩")) {
                                app.go(.shop)
                            }
                            .opacity(0.6)
                        } else if skin.isEventOnly && !owned {
                            option(name: skin.localizedName, art: ArtName.skin(skin.id), on: false, price: nil,
                                   note: String(localized: "한정 이벤트 보상")) {
                                app.showToast(String(localized: "한정 이벤트에서 받을 수 있어요"))
                            }
                            .opacity(0.6)
                        } else {
                            option(name: skin.localizedName, art: ArtName.skin(skin.id), on: equipped == skin.id,
                                   price: owned ? nil : skin.price) {
                                if owned { app.equipSkin(skin, unitId: unitId) } else { app.buySkin(skin) }
                            }
                        }
                    }
                }
            }
        }
    }

    private func option(name: String, art: String, on: Bool, price: Int?, note: String? = nil,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                ArtImage(art, size: 44)
                Text(name).font(.game(10)).lineLimit(1).minimumScaleFactor(0.6)
                if let note {
                    Text(note).font(.game(9)).lineLimit(1).minimumScaleFactor(0.6)
                        .foregroundStyle(Theme.brass)
                } else if let price {
                    HStack(spacing: 2) { ArtImage("ic_gem", size: 12); Text("\(price)").font(.display(11)) }
                } else {
                    Text(on ? String(localized: "장착 중") : String(localized: "장착")).font(.game(10))
                        .foregroundStyle(on ? Theme.brass : Theme.parchment.opacity(0.6))
                }
            }
            .foregroundStyle(Theme.parchment)
            .frame(maxWidth: .infinity).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 10).fill(on ? Theme.brass.opacity(0.25) : Theme.nightDeep.opacity(0.5)))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(on ? Theme.brass : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 결과 공유

/// 공유할 결과 카드 (이미지로 그려 공유 시트에 넘긴다)
struct ShareCardView: View {
    let outcome: BattleOutcome
    let title: String
    let units: [String]

    var body: some View {
        VStack(spacing: 14) {
            Text("슬롯디펜스").font(.display(40)).foregroundStyle(Theme.brass).inkOutline(2)
            Text(title).font(.display(26)).foregroundStyle(Theme.parchment)
            headline
            HStack(spacing: -10) {
                ForEach(Array(units.prefix(5).enumerated()), id: \.offset) { _, id in
                    ArtImage(ArtName.unit(id), size: 70)
                }
            }
            HStack(spacing: 18) {
                stat("ic_skull", "\(outcome.stats.kills)")
                stat("sym_wild", "\(outcome.stats.spins)")
                stat("ic_sword_cross", "\(outcome.stats.bestCombo)")
            }
            Text("App Store에서 슬롯디펜스 검색!").font(.game(16)).foregroundStyle(Theme.parchment.opacity(0.8))
        }
        .padding(30)
        .frame(width: 540, height: 540)
        .background(
            ZStack {
                Theme.night
                RadialGradient(colors: [Theme.brass.opacity(0.35), .clear], center: .center, startRadius: 10, endRadius: 330)
            }
        )
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private var headline: some View {
        switch outcome.mode {
        case .campaign:
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { index in
                    ArtImage(index < outcome.stars ? "ic_star" : "ic_star_empty", size: 56)
                }
            }
        default:
            Text("웨이브 \(outcome.stats.wavesCleared)").font(.display(54)).foregroundStyle(Theme.brass).inkOutline(2)
        }
    }

    private func stat(_ icon: String, _ value: String) -> some View {
        HStack(spacing: 6) {
            ArtImage(icon, size: 30)
            Text(value).font(.display(24)).foregroundStyle(Theme.parchment)
        }
    }
}

/// 결과 화면의 공유 버튼
struct ShareResultButton: View {
    let outcome: BattleOutcome
    let title: String
    let units: [String]
    @State private var image: Image?

    var body: some View {
        Group {
            if let image {
                ShareLink(item: image, message: Text(message),
                          preview: SharePreview(Text("슬롯디펜스"), image: image)) {
                    HStack(spacing: 8) { ArtImage("ic_crown", size: 22); Text("기록 자랑하기") }
                }
                .buttonStyle(GameButtonStyle(color: Theme.sky, textColor: .white, fontSize: 16))
            }
        }
        .onAppear(perform: render)
    }

    private var message: String {
        let link = "https://apps.apple.com/app/id6847358661"
        switch outcome.mode {
        case .campaign(let chapter, let stage):
            return String(localized: "슬롯디펜스 \(chapter)-\(stage) 클리어! 별 \(outcome.stars)개 ⭐ \(link)")
        default:
            return String(localized: "슬롯디펜스에서 \(outcome.stats.wavesCleared)웨이브까지 버텼어요! 이길 수 있어요? \(link)")
        }
    }

    @MainActor private func render() {
        let renderer = ImageRenderer(content: ShareCardView(outcome: outcome, title: title, units: units))
        renderer.scale = 2
        if let uiImage = renderer.uiImage {
            image = Image(uiImage: uiImage)
        }
    }
}
