import SwiftUI

@main
struct PDRTestApp: App {
    @State private var app = AppState()
    @State private var store = Store()
    @State private var progress = ProgressStore(persists: !ScreenshotMode.isOn)
    @Environment(\.scenePhase) private var scenePhase

    init() {
        AppAnalytics.start()
        ReviewPolicy.registerLaunch()
        _ = DataStore.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(store)
                .environment(progress)
                .tint(Palette.brand)
                .appAppearance()
                .onAppear {
                    if ScreenshotMode.isOn && ScreenshotMode.scene != "onboarding" {
                        progress.seedDemo(pool: DataStore.shared.questions(for: app.category))
                    }
                    if !ScreenshotMode.isOn {
                        CloudSync.shared.attach(progress)
                        updateSync()
                    }
                }
                .onChange(of: store.isPremium) { _, _ in updateSync() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                ReviewPolicy.enteredBackground()
                progress.saveNow()
                updateWidgets()
            }
            if phase == .active {
                ReviewPolicy.becameActive()
                Task { await store.refreshEntitlements() }
                CloudSync.shared.pull()
            }
        }
    }

    private func updateSync() {
        CloudSync.shared.setActive(store.isPremium && CloudSync.shared.userEnabled)
    }

    private func updateWidgets() {
        WidgetBridge.update(progress: progress, category: app.category, premium: store.isPremium, examDate: app.examDate)
    }
}
