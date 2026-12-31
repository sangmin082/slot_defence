import SlotDefenseCore
import SwiftUI

struct LobbyView: View {
    @EnvironmentObject private var app: AppState
    @State private var floating = false

    var body: some View {
        let progression = app.progression
        let next = progression.nextStage
        VStack(spacing: 0) {
            HStack {
                GemLabel(amount: progression.save.gems)
                Spacer()
                IconButton(icon: "ic_ranking") { GameCenterManager.shared.showLeaderboards() }
                    .accessibilityLabel(Text("순위"))
                IconButton(icon: "ic_settings") { app.go(.settings) }
                    .accessibilityLabel(Text("설정"))
            }
            .padding(.horizontal, 16).padding(.top, 8)

            Spacer(minLength: 8)
            VStack(spacing: 4) {
                // 로고: 직접 그린 유닛 셋이 깃발처럼 늘어선다
                ZStack {
                    Circle().fill(Theme.brass.opacity(0.10)).frame(width: 250, height: 250)
                    Circle().fill(Theme.brass.opacity(0.10)).frame(width: 190, height: 190)
                    HStack(spacing: -18) {
                        ArtImage("unit_archer", size: 96).rotationEffect(.degrees(-8)).offset(y: 14)
                        ArtImage("unit_sword", size: 124).zIndex(1)
                        ArtImage("unit_mage", size: 96).rotationEffect(.degrees(8)).offset(y: 14)
                    }
                    .offset(y: floating ? -5 : 5)
                    .animation(.easeInOut(duration: 1.8).repeatForever(), value: floating)
                }
                .frame(height: 170)
                Text("슬롯디펜스")
                    .font(.display(50))
                    .lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 16)
                    .foregroundStyle(Theme.brass)
                    .inkOutline(2.4)
                    .shadow(color: Theme.brassDark, radius: 0, x: 0, y: 6)
                Text("돌리고 · 합치고 · 막아라!")
                    .font(.game(17)).foregroundStyle(Theme.parchment.opacity(0.85))
            }
            .onAppear { floating = true }
            Spacer(minLength: 8)

            VStack(spacing: 10) {
                Button {
                    app.startCampaign(chapter: next.chapter, stage: next.stage)
                } label: {
                    VStack(spacing: 2) {
                        HStack(spacing: 8) {
                            ArtImage("ic_play", size: 24)
                            Text("플레이").font(.display(26))
                        }
                        Text("스테이지 \(next.chapter)-\(next.stage) · \(app.data.chapter(next.chapter).localizedName)")
                            .font(.game(13)).opacity(0.75)
                    }
                }
                .buttonStyle(GameButtonStyle())
                Button { app.go(.stageMap) } label: {
                    HStack(spacing: 8) { ArtImage("ic_map", size: 24); Text("스테이지 선택") }
                }
                .buttonStyle(GameButtonStyle(color: Theme.teal, textColor: .white, fontSize: 17))
                EventCard { withAnimation(.spring(response: 0.3)) { showEvent = true } }
                HStack(spacing: 10) {
                    MenuTile(icon: "ic_endless", title: String(localized: "무한 모드"),
                             subtitle: progression.isEndlessUnlocked ? String(localized: "최고 \(progression.save.endlessBestWave) 웨이브")
                                 : String(localized: "챕터 \(app.data.stages.endlessUnlockChapter) 클리어 시 해금"),
                             locked: !progression.isEndlessUnlocked) { app.startEndless() }
                    MenuTile(icon: "ic_daily", title: String(localized: "데일리"),
                             subtitle: dailySubtitle, locked: !progression.isDailyUnlocked) {
                        withAnimation(.spring(response: 0.3)) { showDaily = true }
                    }
                    MenuTile(icon: "ic_skull", title: String(localized: "보스 러시"),
                             subtitle: progression.isBossRushUnlocked ? String(localized: "최고 보스 \(progression.save.bossRushBest)마리")
                                 : String(localized: "챕터 \(app.data.stages.bossRush?.unlockChapter ?? 5) 클리어 시 해금"),
                             locked: !progression.isBossRushUnlocked) { app.startBossRush() }
                }
                HStack(spacing: 10) {
                    MenuTile(icon: "ic_upgrade", title: String(localized: "강화"), subtitle: String(localized: "유닛·슬롯"), locked: false) { app.go(.upgrade) }
                    MenuTile(icon: "ic_missions", title: String(localized: "미션"), subtitle: String(localized: "보상 \(progression.unclaimedMissionCount)개"),
                             locked: false, badge: progression.unclaimedMissionCount) { app.go(.missions) }
                    MenuTile(icon: "ic_shop", title: String(localized: "상점"), subtitle: String(localized: "무료 보석"), locked: false) { app.go(.shop) }
                    MenuTile(icon: "ic_enemy", title: String(localized: "도감"),
                             subtitle: String(localized: "업적 \(progression.save.achievements.count)/\(app.data.achievements.count)"),
                             locked: false) { app.go(.codex) }
                }
            }
            .padding(.horizontal, 16)
            Spacer(minLength: 8)
            BannerAdView()
        }
        .overlay {
            if showDaily {
                DailySheet(playable: dailyPlayable, subtitle: dailySubtitle,
                           onPlay: { showDaily = false; openDaily() },
                           onClose: { withAnimation(.easeOut(duration: 0.15)) { showDaily = false } })
                    .transition(.opacity)
            }
        }
        .overlay {
            if showEvent, let event = app.currentEvent {
                EventSheet(event: event) { withAnimation(.easeOut(duration: 0.15)) { showEvent = false } }
                    .transition(.opacity)
            }
        }
        .overlay {
            if showCheckIn, let reward = app.progression.checkInReward(day: app.today) {
                CheckInPopup(gems: app.data.features.checkIn.gems, todayIndex: reward.dayIndex) {
                    let day = app.today
                    var gained = 0
                    app.mutate { gained = $0.claimCheckIn(day: day) }
                    Haptics.success()
                    AudioManager.shared.play(.coin)
                    app.showToast(String(localized: "출석 보상 보석 +\(gained)"))
                    app.checkAchievements()
                    withAnimation(.easeOut(duration: 0.2)) { showCheckIn = false }
                }
                .transition(.opacity)
            }
        }
        .onAppear {
            if app.demoEventSheet {
                app.demoEventSheet = false
                showEvent = true
            }
            // 튜토리얼을 마친 뒤, 스크린샷 모드가 아닐 때만 띄운다
            let eligible = (app.demoCheckIn || (app.save.tutorialDone && app.screenshot == nil))
                && app.progression.checkInReward(day: app.today) != nil
            if eligible {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    withAnimation(.spring(response: 0.35)) { showCheckIn = true }
                }
            }
        }
    }

    @State private var showCheckIn = false
    @State private var showEvent = false
    @State private var showDaily = false

    private var dailyPlayable: Bool {
        app.progression.dailyAttemptsLeft(day: app.today) > 0 || app.progression.canUnlockDailyExtra(day: app.today)
    }

    private var dailySubtitle: String {
        if !app.progression.isDailyUnlocked { return String(localized: "챕터 1 클리어 시 해금") }
        let left = app.progression.dailyAttemptsLeft(day: app.today)
        if left > 0 { return String(localized: "오늘 \(left)회 남음") }
        if app.progression.canUnlockDailyExtra(day: app.today) { return String(localized: "광고 보고 1회 더") }
        return String(localized: "내일 다시")
    }

    private func openDaily() {
        let day = app.today
        if app.progression.dailyAttemptsLeft(day: day) > 0 {
            app.startDaily()
        } else if app.progression.canUnlockDailyExtra(day: day) {
            guard AdManager.shared.isRewardedReady else {
                app.showToast(String(localized: "광고를 불러오는 중이에요. 잠시 후 다시 시도해 주세요."))
                return
            }
            AdManager.shared.showRewarded { earned in
                if earned {
                    app.mutate { $0.unlockDailyExtra(day: day) }
                    app.startDaily()
                }
            }
        }
    }
}

struct MenuTile: View {
    let icon: String
    let title: String
    let subtitle: String
    let locked: Bool
    var badge: Int = 0
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                ZStack {
                    ArtImage(icon, size: 34).opacity(locked ? 0.35 : 1)
                    if locked { ArtImage("ic_lock", size: 22).offset(x: 12, y: 10) }
                }
                Text(title).font(.game(15))
                Text(subtitle).font(.game(11))
                    .foregroundStyle(Theme.parchment.opacity(0.6)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(Theme.parchment)
            .frame(maxWidth: .infinity, minHeight: 88)
            .padding(.horizontal, 4)
            .panel()
            .overlay(alignment: .topTrailing) {
                if badge > 0 {
                    Text("\(badge)").font(.display(13)).foregroundStyle(.white)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Theme.crimson))
                        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2.5))
                        .offset(x: 5, y: -5)
                }
            }
            .opacity(locked ? 0.7 : 1)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .disabled(locked)
    }
}
