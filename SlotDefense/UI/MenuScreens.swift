import SlotDefenseCore
import SwiftUI

// MARK: - 스테이지 맵

struct StageMapView: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        let chapter = app.selectedChapter
        let params = app.data.chapter(chapter)
        let progression = app.progression
        VStack(spacing: 10) {
            ScreenHeader(title: String(localized: "스테이지"), onBack: { app.go(.lobby) },
                         trailing: AnyView(GemLabel(amount: progression.save.gems)))
            HStack {
                IconButton(icon: "ic_back", size: 40) {
                    app.selectedChapter = max(1, chapter - 1)
                }
                .disabled(chapter <= 1)
                .opacity(chapter <= 1 ? 0.35 : 1)
                Spacer()
                HStack(spacing: 10) {
                    ArtImage(ArtName.enemy(params.bossId), size: 58)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("챕터 \(chapter)").font(.game(14)).foregroundStyle(Theme.parchment.opacity(0.65))
                        Text(params.localizedName).font(.display(24)).foregroundStyle(Theme.parchment).inkOutline(1.2)
                        HStack(spacing: 4) {
                            ArtImage("ic_star", size: 18)
                            Text("\(progression.chapterStars(chapter))/\(app.data.stagesPerChapter * 3)")
                                .font(.display(14)).foregroundStyle(Theme.brass)
                        }
                    }
                }
                Spacer()
                IconButton(icon: "ic_back", size: 40) {
                    app.selectedChapter = min(app.data.chapterCount, chapter + 1)
                }
                .scaleEffect(x: -1, y: 1)
                .disabled(chapter >= app.data.chapterCount)
                .opacity(chapter >= app.data.chapterCount ? 0.35 : 1)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .panel()
            .padding(.horizontal, 14)

            if let tip = featureText(params.feature) {
                HStack(spacing: 8) {
                    ArtImage("ic_hint", size: 22)
                    Text(tip).font(.game(14)).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .parchment()
                .padding(.horizontal, 14)
            }

            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 14) {
                    ForEach(1...app.data.stagesPerChapter, id: \.self) { stage in
                        StageNode(chapter: chapter, stage: stage)
                    }
                }
                .padding(16)
            }
            BannerAdView()
        }
        .gesture(DragGesture(minimumDistance: 40).onEnded { value in
            if value.translation.width < -60 { app.selectedChapter = min(app.data.chapterCount, chapter + 1) }
            if value.translation.width > 60 { app.selectedChapter = max(1, chapter - 1) }
        })
        .animation(.easeInOut(duration: 0.2), value: app.selectedChapter)
    }

    private func featureText(_ feature: String) -> String? {
        switch feature {
        case "basic": return String(localized: "기본: 스핀으로 소환하고 3개를 합성하세요")
        case "hold": return String(localized: "새 요소: HOLD — 릴 하나를 고정하고 다시 돌리기")
        case "seven": return String(localized: "새 요소: 행운의 7 — 777 이면 신화 소환")
        case "flying": return String(localized: "새 요소: 비행 적 — 검사는 공격 불가")
        case "shield": return String(localized: "새 요소: 방어막 적 — 광역 공격이 효과적")
        case "split": return String(localized: "새 요소: 분열 적 — 처치하면 나뉘어요")
        case "regen": return String(localized: "새 요소: 재생 보스 — 빠르게 처치하세요")
        case "curse": return String(localized: "새 요소: 심볼 저주 — 일부 심볼이 봉인돼요")
        case "speed": return String(localized: "새 요소: 폭풍 웨이브 — 적이 빨라져요")
        case "all": return String(localized: "최종 챕터: 모든 위협이 한꺼번에!")
        default: return nil
        }
    }
}

struct StageNode: View {
    @EnvironmentObject private var app: AppState
    let chapter: Int
    let stage: Int

    var body: some View {
        let unlocked = app.progression.isUnlocked(chapter, stage)
        let stars = app.progression.stars(chapter, stage)
        let boss = app.generator.isBossStage(stage)
        let next = app.progression.nextStage
        let isNext = next.chapter == chapter && next.stage == stage
        Button {
            app.startCampaign(chapter: chapter, stage: stage)
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    let fill: Color = unlocked ? (boss ? Theme.crimson : (isNext ? Theme.brass : Theme.slateLight)) : Theme.nightDeep
                    Circle().fill(Theme.ink).frame(width: 66, height: 66).offset(y: 4)
                    Circle().fill(fill).frame(width: 66, height: 66)
                    Circle().fill(.white.opacity(0.22)).frame(width: 40, height: 14).offset(x: -8, y: -20)
                    Circle().strokeBorder(Theme.ink, lineWidth: 3).frame(width: 66, height: 66)
                    if unlocked {
                        VStack(spacing: -2) {
                            if boss { ArtImage(stage == app.data.stagesPerChapter ? "ic_crown" : "ic_skull", size: 22) }
                            Text("\(chapter)-\(stage)").font(.display(boss ? 16 : 20))
                                .foregroundStyle(isNext && !boss ? Theme.ink : Theme.parchment)
                        }
                    } else {
                        ArtImage("ic_lock", size: 28).opacity(0.7)
                    }
                }
                .scaleEffect(isNext ? 1.08 : 1)
                HStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { index in
                        ArtImage(index < stars ? "ic_star" : "ic_star_empty", size: 17)
                            .offset(y: index == 1 ? -2 : 0)
                    }
                }
                .opacity(unlocked ? 1 : 0.35)
            }
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
        .accessibilityLabel(Text("스테이지 \(chapter)-\(stage), 별 \(stars)개"))
    }
}

// MARK: - 강화

struct UpgradeView: View {
    @EnvironmentObject private var app: AppState
    @State private var tab = 0
    @State private var info: UnitDef?

    var body: some View {
        VStack(spacing: 10) {
            ScreenHeader(title: String(localized: "강화"), onBack: { app.go(.lobby) },
                         trailing: AnyView(GemLabel(amount: app.progression.save.gems)))
            HStack(spacing: 10) {
                TabChip(title: String(localized: "유닛"), on: tab == 0) { tab = 0 }
                TabChip(title: String(localized: "슬롯"), on: tab == 1) { tab = 1 }
            }
            .padding(.horizontal, 16)
            ScrollView {
                VStack(spacing: 10) {
                    if tab == 0 {
                        Text("유닛을 누르면 능력치를 볼 수 있어요")
                            .font(.game(13)).foregroundStyle(Theme.parchment.opacity(0.55))
                        ForEach(app.data.units) { unit in
                            UnitUpgradeRow(unit: unit) {
                                withAnimation(.spring(response: 0.3)) { info = unit }
                            }
                        }
                    } else {
                        ForEach(app.data.upgrades.slot) { params in
                            SlotUpgradeRow(params: params)
                        }
                    }
                }
                .padding(16)
            }
            BannerAdView()
        }
        .onAppear {
            if let id = app.demoUnitInfo, let def = app.data.unit(id) {
                info = def
                app.demoUnitInfo = nil
            }
        }
        .overlay {
            if let info {
                UnitInfoCard(def: info, grade: 1, showsSkins: true) {
                    withAnimation(.easeOut(duration: 0.15)) { self.info = nil }
                }
            }
        }
    }
}

struct UnitUpgradeRow: View {
    @EnvironmentObject private var app: AppState
    let unit: UnitDef
    var showInfo: () -> Void = {}

    var body: some View {
        let progression = app.progression
        let level = progression.unitLevel(unit.id)
        let cost = progression.unitUpgradeCost(unit.id)
        let locked = unit.mythic && !progression.unlockedMythics.contains(unit.id)
        HStack(spacing: 12) {
            Button(action: showInfo) {
            HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                ZStack {
                    ArtImage(ArtName.unit(unit.id), size: 58)
                        .saturation(locked ? 0 : 1)
                        .opacity(locked ? 0.4 : 1)
                    if locked { ArtImage("ic_lock", size: 28) }
                }
                .frame(width: 66, height: 66)
                .parchment()
                ArtImage("ic_info", size: 20).offset(x: 5, y: 2)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(unit.localizedName).font(.display(18))
                    Text("Lv.\(level)").font(.display(14)).foregroundStyle(Theme.brass)
                    if progression.awakenStage(unit.id) > 0 {
                        Text(String(repeating: "★", count: progression.awakenStage(unit.id)))
                            .font(.display(13)).foregroundStyle(Theme.grade(5))
                            .accessibilityLabel(Text("각성 \(progression.awakenStage(unit.id))단계"))
                    }
                }
                Text(roleText).font(.game(12)).foregroundStyle(Theme.parchment.opacity(0.6))
                Text("공격력 +\(Int((progression.unitDamageMultiplier(unit.id) - 1) * 100))% · 공속 +\(Int((progression.unitSpeedMultiplier(unit.id) - 1) * 100))%")
                    .font(.game(12)).foregroundStyle(Theme.good)
                if locked, let chapter = unit.unlockChapter {
                    Text("챕터 \(chapter) 보스 처치 시 해금").font(.game(12)).foregroundStyle(Theme.brass)
                }
            }
            }
            .foregroundStyle(Theme.parchment)
            .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("\(unit.localizedName) 능력치 보기"))
            Spacer()
            if cost == nil, let awaken = progression.awakenCost(unit.id), !locked {
                UpgradeButton(cost: awaken, gems: progression.save.gems, title: String(localized: "각성")) {
                    app.awaken(unit)
                }
            } else {
                UpgradeButton(cost: cost, gems: progression.save.gems) {
                    app.mutate { try? $0.upgradeUnit(unit.id) }
                    AudioManager.shared.play(.merge)
                    Haptics.success()
                }
            }
        }
        .padding(12)
        .panel()
    }

    private var roleText: String {
        switch unit.role {
        case .melee: return String(localized: "단일 근접 · 높은 DPS · 비행 적 공격 불가")
        case .ranged: return String(localized: "단일 원거리 · 긴 사거리 · 빠른 공속")
        case .splash: return String(localized: "광역 마법 · 방어막에 2배")
        case .slowSplash: return String(localized: "광역 폭발 + 이동 속도 감소")
        case .mythicNuke: return String(localized: "신화 · 주기적으로 필드 전체 화염")
        case .mythicBuff: return String(localized: "신화 · 모든 아군 공속 +30%")
        case .mythicFreeze: return String(localized: "신화 · 주기적으로 모든 적 빙결")
        case .mythicExecute: return String(localized: "신화 · 체력 20% 미만 적 즉시 처형")
        case .mythicChain: return String(localized: "신화 · 주기적으로 강한 적 여럿에게 번개")
        case .mythicPierce: return String(localized: "신화 · 방패 무시, 보스에게 강함")
        }
    }
}

struct SlotUpgradeRow: View {
    @EnvironmentObject private var app: AppState
    let params: SlotUpgradeParams

    var body: some View {
        let progression = app.progression
        let level = progression.slotLevel(params.id)
        HStack(spacing: 12) {
            ArtImage(ArtName.upgrade(params.id.rawValue), size: 50)
                .frame(width: 66, height: 66)
                .parchment()
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(params.localizedName).font(.display(18))
                    Text("\(level)/\(params.maxLevel)").font(.display(14)).foregroundStyle(Theme.brass)
                }
                LevelPips(level: level, max: params.maxLevel)
                Text(effect(progression.slotValue(params.id))).font(.game(13)).foregroundStyle(Theme.good)
            }
            Spacer()
            UpgradeButton(cost: progression.slotUpgradeCost(params.id), gems: progression.save.gems) {
                app.mutate { try? $0.upgradeSlot(params.id) }
                AudioManager.shared.play(.merge)
                Haptics.success()
            }
        }
        .padding(12)
        .panel()
    }

    private func effect(_ value: Int) -> String {
        switch params.id {
        case .startGold: return String(localized: "시작 골드 +\(value)")
        case .spinDiscount: return String(localized: "스핀 비용 -\(value)")
        case .pityReduce: return String(localized: "천장 -\(value)회")
        case .coinBonus: return String(localized: "코인 심볼 골드 +\(value)")
        }
    }
}

struct UpgradeButton: View {
    let cost: Int?
    let gems: Int
    var title: String = String(localized: "강화")
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if let cost {
                VStack(spacing: 0) {
                    Text(title).font(.display(15))
                    HStack(spacing: 2) {
                        ArtImage("ic_gem", size: 15)
                        Text("\(cost)").font(.display(14)).monospacedDigit()
                    }
                }
                .frame(width: 74, height: 50)
                .chunky(fill: gems >= cost ? Theme.brass : Theme.slateLight)
                .foregroundStyle(gems >= cost ? Theme.ink : Theme.parchment.opacity(0.55))
            } else {
                Text("MAX").font(.display(16)).frame(width: 74, height: 50)
                    .chunky(fill: Theme.grade(4))
                    .foregroundStyle(Theme.ink)
            }
        }
        .buttonStyle(.plain)
        .disabled(cost == nil || gems < (cost ?? 0))
    }
}

// MARK: - 상점

/// 영웅 스킨 팩 (현금 인앱결제, 꾸미기 전용 — 능력치는 그대로)
struct SkinPackCard: View {
    @EnvironmentObject private var app: AppState
    @ObservedObject private var iap = IAPManager.shared

    var body: some View {
        let skins = app.progression.skins(inPack: IAPManager.skinPackID)
        let owned = !skins.isEmpty && skins.allSatisfy { app.progression.ownsSkin($0.id) }
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                ForEach(skins) { skin in
                    VStack(spacing: 2) {
                        ArtImage(ArtName.skin(skin.id), size: 62)
                        Text(skin.localizedName).font(.game(11)).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text("영웅 스킨 팩").font(.display(24)).inkOutline(1.2)
            Text("한정 스킨 3종을 바로 받아요. 모습만 바뀌고 능력치는 그대로예요.")
                .font(.game(14)).multilineTextAlignment(.center).foregroundStyle(Theme.parchment.opacity(0.75))
            if owned {
                HStack(spacing: 6) {
                    ArtImage("ic_check", size: 24)
                    Text("구매 완료").font(.display(18)).foregroundStyle(Theme.good)
                }
            } else {
                Button {
                    Task { await iap.buySkinPack() }
                } label: {
                    Text(iap.skinPackProduct.map { String(localized: "구매 \($0.displayPrice)") } ?? String(localized: "구매"))
                }
                .buttonStyle(GameButtonStyle())
                .disabled(iap.isPurchasing)
            }
        }
        .foregroundStyle(Theme.parchment)
        .padding(18)
        .panel()
    }
}

struct ShopView: View {
    @EnvironmentObject private var app: AppState
    @ObservedObject private var iap = IAPManager.shared
    @ObservedObject private var ads = AdManager.shared

    var body: some View {
        let left = app.progression.freeGemAdsLeft(day: app.today)
        VStack(spacing: 12) {
            ScreenHeader(title: String(localized: "상점"), onBack: { app.go(.lobby) },
                         trailing: AnyView(GemLabel(amount: app.progression.save.gems)))
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 10) {
                        ArtImage("ic_noads", size: 76)
                        Text("광고 제거").font(.display(24)).inkOutline(1.2)
                        Text("전면 광고와 배너가 사라지고, 무료 스핀을 스테이지마다 1회 광고 없이 받아요. 부활·보상 2배 같은 선택형 광고는 그대로 쓸 수 있어요.")
                            .font(.game(14)).multilineTextAlignment(.center).foregroundStyle(Theme.parchment.opacity(0.75))
                        if iap.adsRemoved || app.progression.save.adsRemoved {
                            HStack(spacing: 6) {
                                ArtImage("ic_check", size: 24)
                                Text("구매 완료").font(.display(18)).foregroundStyle(Theme.good)
                            }
                        } else {
                            Button {
                                Task { await iap.buyRemoveAds() }
                            } label: {
                                Text(iap.removeAdsProduct.map { String(localized: "구매 \($0.displayPrice)") } ?? String(localized: "구매"))
                            }
                            .buttonStyle(GameButtonStyle())
                            .disabled(iap.isPurchasing)
                        }
                    }
                    .padding(18)
                    .panel()

                    SkinPackCard()

                    VStack(spacing: 10) {
                        ArtImage("ic_gem", size: 70)
                        Text("무료 보석").font(.display(24)).inkOutline(1.2)
                        Text("광고를 보고 보석 \(app.data.upgrades.gems.freeGemsAd)개 받기 · 오늘 \(left)회 남음")
                            .font(.game(14)).foregroundStyle(Theme.parchment.opacity(0.75))
                        Button {
                            ads.showRewarded { earned in
                                guard earned else { return }
                                var gained = 0
                                app.mutate { gained = $0.grantFreeGems(day: app.today) }
                                if gained > 0 { app.showToast(String(localized: "보석 +\(gained)")) }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                ArtImage("ic_ad", size: 24)
                                Text(ads.isRewardedReady ? String(localized: "광고 보기") : String(localized: "광고 준비 중…"))
                            }
                        }
                        .buttonStyle(GameButtonStyle(color: Theme.teal, textColor: .white))
                        .disabled(left <= 0 || !ads.isRewardedReady)
                    }
                    .padding(18)
                    .panel()

                    SettingButton(title: String(localized: "구매 복원"), icon: "ic_restore") {
                        Task { await iap.restore() }
                    }
                    .disabled(iap.isPurchasing)
                    Text("보석은 판매하지 않아요. 플레이와 광고 보상으로만 얻을 수 있어요.")
                        .font(.game(12)).foregroundStyle(Theme.parchment.opacity(0.5)).multilineTextAlignment(.center)
                }
                .padding(16)
            }
        }
        .onChange(of: iap.message) { _, message in
            if let message {
                app.showToast(message)
                iap.message = nil
            }
        }
    }
}

// MARK: - 일일 미션

struct MissionsView: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        VStack(spacing: 12) {
            ScreenHeader(title: String(localized: "일일 미션"), onBack: { app.go(.lobby) },
                         trailing: AnyView(GemLabel(amount: app.progression.save.gems)))
            Text("매일 자정에 새 미션 3개가 나와요").font(.game(14)).foregroundStyle(Theme.parchment.opacity(0.7))
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(app.progression.save.missions.entries) { entry in
                        if let def = app.progression.mission(entry.id) {
                            MissionRow(entry: entry, def: def)
                        }
                    }
                }
                .padding(16)
            }
            BannerAdView()
        }
        .onAppear { app.mutate { $0.refreshMissions(day: app.today) } }
    }
}

struct MissionRow: View {
    @EnvironmentObject private var app: AppState
    let entry: MissionProgress
    let def: MissionDef

    var body: some View {
        let done = entry.progress >= def.target
        HStack(spacing: 12) {
            ArtImage(entry.claimed ? "ic_check" : "ic_missions", size: 40)
            VStack(alignment: .leading, spacing: 6) {
                Text(def.localizedText).font(.display(16))
                ChunkyBar(progress: Double(min(entry.progress, def.target)) / Double(max(1, def.target)), color: Theme.brass)
                Text("\(entry.progress)/\(def.target)").font(.game(12)).foregroundStyle(Theme.parchment.opacity(0.65))
            }
            Spacer()
            Button {
                var gained = 0
                app.mutate { gained = $0.claimMission(entry.id) }
                if gained > 0 {
                    AudioManager.shared.play(.coin)
                    Haptics.success()
                    app.showToast(String(localized: "보석 +\(gained)"))
                }
            } label: {
                Group {
                    if entry.claimed {
                        Text("완료").font(.display(15))
                    } else {
                        HStack(spacing: 3) {
                            ArtImage("ic_gem", size: 18)
                            Text("\(def.reward)").font(.display(16))
                        }
                    }
                }
                .frame(width: 74, height: 46)
                .chunky(fill: done && !entry.claimed ? Theme.brass : Theme.slateLight)
                .foregroundStyle(done && !entry.claimed ? Theme.ink : Theme.parchment.opacity(0.55))
            }
            .buttonStyle(.plain)
            .disabled(!done || entry.claimed)
        }
        .padding(14)
        .panel()
    }
}

// MARK: - 설정

struct SettingsView: View {
    @EnvironmentObject private var app: AppState
    @ObservedObject private var iap = IAPManager.shared
    @ObservedObject private var ads = AdManager.shared
    @State private var confirmReset = false

    var body: some View {
        let settings = app.save.settings
        VStack(spacing: 12) {
            ScreenHeader(title: String(localized: "설정"), onBack: { app.go(.lobby) })
            ScrollView {
                VStack(spacing: 10) {
                    SettingToggle(title: String(localized: "효과음"), icon: "ic_sound", on: settings.sound) {
                        app.updateSettings { $0.sound.toggle() }
                    }
                    SettingToggle(title: String(localized: "배경음악"), icon: "ic_music", on: settings.music) {
                        app.updateSettings { $0.music.toggle() }
                    }
                    SettingToggle(title: String(localized: "알림 (출석·이벤트)"), icon: "ic_daily", on: settings.notifications) {
                        app.updateSettings { $0.notifications.toggle() }
                        if app.save.settings.notifications { NotificationManager.shared.requestPermissionIfNeeded() }
                        app.scheduleNotifications()
                    }
                    SettingToggle(title: String(localized: "진동"), icon: "ic_vibrate", on: settings.haptics) {
                        app.updateSettings { $0.haptics.toggle() }
                    }
                    SettingButton(title: String(localized: "구매 복원"), icon: "ic_restore") {
                        Task { await iap.restore() }
                    }
                    if ads.privacyOptionsRequired {
                        SettingButton(title: String(localized: "개인정보 옵션 (광고 동의)"), icon: "ic_lock") {
                            ads.presentPrivacyOptions()
                        }
                    }
                    SettingButton(title: String(localized: "Game Center 순위"), icon: "ic_ranking") {
                        GameCenterManager.shared.showLeaderboards()
                    }
                    Link(destination: URL(string: "https://github.com/sangmin082/slot_defence/blob/main/docs/privacy_policy.md")!) {
                        SettingRowLabel(title: String(localized: "개인정보처리방침"), icon: "ic_lock")
                    }
                    Link(destination: URL(string: "https://github.com/sangmin082/slot_defence/blob/main/docs/support.md")!) {
                        SettingRowLabel(title: String(localized: "문의·도움말"), icon: "ic_hint")
                    }
                    SettingRowLabel(title: CloudSync.shared.isAvailable ? String(localized: "iCloud 동기화 켜짐")
                                        : String(localized: "iCloud 동기화 꺼짐 (기기 설정에서 iCloud 로그인)"), icon: "ic_restore",
                                    trailing: AnyView(EmptyView()))
                        .opacity(CloudSync.shared.isAvailable ? 1 : 0.6)
                    SettingButton(title: String(localized: "진행 상황 초기화"), icon: "ic_warning") { confirmReset = true }
                    Text("버전 \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
                        .font(.game(13)).foregroundStyle(Theme.parchment.opacity(0.45)).padding(.top, 8)
                }
                .padding(16)
            }
        }
        .alert("진행 상황을 모두 지울까요?", isPresented: $confirmReset) {
            Button("지우기", role: .destructive) { app.resetProgress() }
            Button("취소", role: .cancel) {}
        } message: {
            Text("별·보석·강화가 모두 사라지고 되돌릴 수 없어요. iCloud 로 연결된 다른 기기의 기록도 함께 지워져요. 광고 제거 구매는 유지돼요.")
        }
        .onChange(of: iap.message) { _, message in
            if let message {
                app.showToast(message)
                iap.message = nil
            }
        }
    }
}

struct SettingRowLabel: View {
    let title: String
    let icon: String
    var trailing: AnyView? = nil

    var body: some View {
        HStack {
            ArtImage(icon, size: 30)
            Text(title).font(.game(17))
            Spacer()
            if let trailing { trailing } else { ArtImage("ic_back", size: 18).scaleEffect(x: -1, y: 1).opacity(0.6) }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .panel()
    }
}

struct SettingButton: View {
    let title: String
    let icon: String
    let action: () -> Void
    var body: some View {
        Button(action: action) { SettingRowLabel(title: title, icon: icon) }
            .buttonStyle(.plain)
    }
}

struct SettingToggle: View {
    let title: String
    let icon: String
    let on: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            SettingRowLabel(title: title, icon: icon, trailing: AnyView(
                Text(on ? "ON" : "OFF").font(.display(15))
                    .frame(width: 56, height: 30)
                    .background(Capsule().fill(on ? Theme.teal : Theme.nightDeep))
                    .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
                    .foregroundStyle(on ? .white : Theme.parchment.opacity(0.5))
            ))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 공용 작은 부품

/// 잉크 외곽선 + 아랫단이 있는 작은 버튼 모양
extension View {
    func chunky(fill: Color, radius: CGFloat = 12) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(
            ZStack {
                shape.fill(Theme.ink).offset(y: 3)
                shape.fill(fill)
                shape.strokeBorder(Theme.ink, lineWidth: 2.5)
            }
        )
    }
}

struct TabChip: View {
    let title: String
    let on: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.display(17))
                .lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 4)
                .frame(maxWidth: .infinity).frame(height: 40)
                .chunky(fill: on ? Theme.brass : Theme.slate)
                .foregroundStyle(on ? Theme.ink : Theme.parchment.opacity(0.6))
        }
        .buttonStyle(.plain)
    }
}

struct ChunkyBar: View {
    let progress: Double
    var color: Color = Theme.brass
    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.nightDeep)
                Capsule().fill(color)
                    .frame(width: max(0, (proxy.size.width - 4) * min(1, progress)))
                    .padding(.leading, 2)
                Capsule().strokeBorder(Theme.ink, lineWidth: 2.5)
            }
        }
        .frame(height: 14)
    }
}

struct LevelPips: View {
    let level: Int
    let max: Int
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<max, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2)
                    .fill(index < level ? Theme.brass : Theme.nightDeep)
                    .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Theme.ink, lineWidth: 1.5))
                    .frame(width: 12, height: 8)
            }
        }
    }
}
