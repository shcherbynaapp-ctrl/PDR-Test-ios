import Foundation

/// Debug-only mode for App Store screenshots in the simulator: launch with
/// `-screenshotScene <scene>` (home, topics, question, exam, result, signs, crossings, daily, stats, plan,
/// rules, stats, paywall, onboarding). Shows demo progress and Premium.
/// Release builds never turn it on.
enum ScreenshotMode {
    static let scene: String? = {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "screenshotScene")
        #else
        return nil
        #endif
    }()

    static var isOn: Bool { scene != nil }
    /// Paywall and onboarding scenes show the free version, the rest Premium.
    static var premium: Bool { isOn && scene != "paywall" && scene != "onboarding" }
}
