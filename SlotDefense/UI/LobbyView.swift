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
                Button { app.go(.settings) } label: {
                    Image(systemName: "gearshape.fill").font(.system(size: 20, weight: .bold))
                        .frame(width: 42, height: 42).background(Circle().fill(.white.opacity(0.12)))
                }
                .accessibilityLabel(Text("설정"))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16).padding(.top, 8)

            Spacer(minLength: 8)
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(["⚔️", "🏹", "🔮"], id: \.self) { emoji in
                        Text(emoji).font(.system(size: 40))
                            .frame(width: 62, height: 62)
                            .background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.92)))
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 18).fill(Color(red: 0.35, green: 0.18, blue: 0.45)))
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.gold, lineWidth: 3))
                .offset(y: floating ? -6 : 6)
                .animation(.easeInOut(duration: 1.6).repeatForever(), value: floating)
                Text("슬롯디펜스")
                    .font(.system(size: 42, weight: .black, design: .rounded))
                    .foregroundStyle(LinearGradient(colors: [Color(red: 1, green: 0.9, blue: 0.5), Theme.gold], startPoint: .top, endPoint: .bottom))
                    .shadow(color: .orange.opacity(0.6), radius: 10)
                Text("돌리고 · 합치고 · 막아라!")
                    .font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(.white.opacity(0.75))
            }
            .onAppear { floating = true }
            Spacer(minLength: 8)

            VStack(spacing: 10) {
                Button {
                    app.startCampaign(chapter: next.chapter, stage: next.stage)
                } label: {
                    VStack(spacing: 2) {
                        Text("▶ 플레이").font(.system(size: 24, weight: .black, design: .rounded))
                        Text("스테이지 \(next.chapter)-\(next.stage) · \(app.data.chapter(next.chapter).localizedName)")
                            .font(.system(size: 13, weight: .bold, design: .rounded)).opacity(0.75)
                    }
                }
                .buttonStyle(GameButtonStyle())
                Button { app.go(.stageMap) } label: { Label("스테이지 선택", systemImage: "map.fill") }
                    .buttonStyle(GameButtonStyle(color: Theme.panelLight, textColor: .white))
                HStack(spacing: 10) {
                    MenuTile(icon: "♾️", title: String(localized: "무한 모드"),
                             subtitle: progression.isEndlessUnlocked ? String(localized: "최고 \(progression.save.endlessBestWave) 웨이브")
                                 : String(localized: "챕터 \(app.data.stages.endlessUnlockChapter) 클리어 시 해금"),
                             locked: !progression.isEndlessUnlocked) { app.startEndless() }
                    MenuTile(icon: "📅", title: String(localized: "데일리"),
                             subtitle: dailySubtitle, locked: !progression.isDailyUnlocked || !dailyPlayable) { openDaily() }
                }
                HStack(spacing: 10) {
                    MenuTile(icon: "⬆️", title: String(localized: "강화"), subtitle: String(localized: "유닛·슬롯"), locked: false) { app.go(.upgrade) }
                    MenuTile(icon: "📜", title: String(localized: "미션"), subtitle: String(localized: "보상 \(progression.unclaimedMissionCount)개"),
                             locked: false, badge: progression.unclaimedMissionCount) { app.go(.missions) }
                    MenuTile(icon: "🛒", title: String(localized: "상점"), subtitle: String(localized: "무료 보석"), locked: false) { app.go(.shop) }
                    MenuTile(icon: "🏆", title: String(localized: "순위"), subtitle: "Game Center", locked: false) {
                        GameCenterManager.shared.showLeaderboards()
                    }
                }
            }
            .padding(.horizontal, 16)
            Spacer(minLength: 8)
            BannerAdView()
        }
    }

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
                Text(locked ? "🔒" : icon).font(.system(size: 26))
                Text(title).font(.system(size: 14, weight: .heavy, design: .rounded))
                Text(subtitle).font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.65)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 84)
            .padding(.horizontal, 4)
            .panel()
            .overlay(alignment: .topTrailing) {
                if badge > 0 {
                    Text("\(badge)").font(.system(size: 12, weight: .black))
                        .frame(width: 22, height: 22).background(Circle().fill(Theme.danger)).offset(x: 4, y: -4)
                }
            }
            .opacity(locked ? 0.55 : 1)
        }
        .foregroundStyle(.white)
        .disabled(locked)
    }
}
