import Foundation

/// When to ask “Do you like the app?”: after a passed exam or a good practice
/// session, not before the 3rd launch, at most once in 60 days, never after
/// the learner said they don't like it or already rated.
enum ReviewPolicy {
    private static let launchesKey = "review.launches"
    private static let lastAskKey = "review.lastAsk"
    private static let doneKey = "review.done"

    static func registerLaunch() {
        UserDefaults.standard.set(UserDefaults.standard.integer(forKey: launchesKey) + 1, forKey: launchesKey)
    }

    static var shouldAsk: Bool {
        let d = UserDefaults.standard
        guard !ScreenshotMode.isOn, !d.bool(forKey: doneKey), d.integer(forKey: launchesKey) >= 3 else { return false }
        let last = d.double(forKey: lastAskKey)
        return last == 0 || Date().timeIntervalSince1970 - last > 60 * 86_400
    }

    static func asked() {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastAskKey)
    }

    static func finished() {
        UserDefaults.standard.set(true, forKey: doneKey)
    }
}
