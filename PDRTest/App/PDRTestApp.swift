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
                }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { progress.saveNow() }
            if phase == .active { Task { await store.refreshEntitlements() } }
        }
    }
}
