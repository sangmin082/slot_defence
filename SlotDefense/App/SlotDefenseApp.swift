import SwiftUI

@main
struct SlotDefenseApp: App {
    @StateObject private var app = AppState.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .preferredColorScheme(.dark)
                .statusBarHidden()
                .onAppear { app.launch() }
                .onOpenURL { app.open($0) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                app.persist()
                app.scheduleNotifications()
            }
            if phase == .active { app.mutate { $0.refreshMissions(day: app.today) } }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        ZStack {
            Theme.backgroundGradient.ignoresSafeArea()
            switch app.route {
            case .lobby: LobbyView().transition(.opacity)
            case .stageMap: StageMapView().transition(.move(edge: .trailing))
            case .upgrade: UpgradeView().transition(.move(edge: .trailing))
            case .shop: ShopView().transition(.move(edge: .trailing))
            case .missions: MissionsView().transition(.move(edge: .trailing))
            case .settings: SettingsView().transition(.move(edge: .trailing))
            case .codex: CodexView().transition(.move(edge: .trailing))
            case .battle(let config): BattleView(config: config).id(config.id).transition(.opacity)
            }
            if let toast = app.toast {
                VStack {
                    Text(toast)
                        .font(.display(16))
                        .padding(.horizontal, 18).padding(.vertical, 10)
                        .parchment()
                        .padding(.top, 60)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .allowsHitTesting(false)
            }
        }
    }
}
