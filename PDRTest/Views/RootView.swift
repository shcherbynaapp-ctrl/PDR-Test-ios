import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(ProgressStore.self) private var progress

    var body: some View {
        @Bindable var app = app
        Group {
            if app.onboarded {
                tabs
                    .transition(.opacity)
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        .sheet(item: $app.paywall) { PaywallView(request: $0) }
        .fullScreenCover(item: $app.session) { SessionView(request: $0).id($0.id) }
        .fullScreenCover(isPresented: $app.examRunning) { ExamView() }
        .onAppear(perform: openScreenshotScene)
        .onOpenURL { url in
            // pdrtest://daily from the widgets.
            guard app.onboarded, url.scheme == "pdrtest", url.host == "daily",
                  app.session == nil, !app.examRunning else { return }
            app.paywall = nil
            let pool = DataStore.shared.questions(for: app.category).filter { Access.isOpen($0, premium: store.isPremium) }
            app.selectedTab = .home
            app.session = SessionRequest(kind: .daily, title: "Виклик дня", questionIds: progress.dailyQuestionIds(pool: pool))
        }
    }

    private var tabs: some View {
        @Bindable var app = app
        return TabView(selection: $app.selectedTab) {
            HomeView()
                .tabItem { Label("Головна", systemImage: "house.fill") }
                .tag(AppState.Tab.home)
            TopicsView()
                .tabItem { Label("Теми", systemImage: "list.bullet.rectangle") }
                .tag(AppState.Tab.themes)
            RulesView()
                .tabItem { Label("ПДР", systemImage: "book.closed") }
                .tag(AppState.Tab.rules)
            SignsView()
                .tabItem { Label("Знаки", systemImage: "exclamationmark.triangle") }
                .tag(AppState.Tab.signs)
            SettingsView()
                .tabItem { Label("Профіль", systemImage: "person.crop.circle") }
                .tag(AppState.Tab.profile)
        }
    }

    /// Opens the screen named by `-screenshotScene` (Debug only).
    private func openScreenshotScene() {
        guard let scene = ScreenshotMode.scene else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            switch scene {
            case "topics": app.selectedTab = .themes
            case "rules": app.selectedTab = .rules
            case "signs": app.selectedTab = .signs
            case "profile": app.selectedTab = .profile
            case "exam", "result": app.examRunning = true
            case "question":
                let ids = DataStore.shared.questionsBySection["16.2"]?.prefix(20).map(\.id) ?? []
                app.session = SessionRequest(kind: .theme("16.2"), title: "Проїзд перехресть", questionIds: ids, startIndex: 3)
            case "paywall": app.showPaywall(.home)
            default: break
            }
        }
    }
}
