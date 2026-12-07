import Foundation

/// Public pages of the app (GitHub Pages), also used in App Store Connect.
enum Links {
    static let site = URL(string: "https://shcherbynaapp-ctrl.github.io/PDR-Test-ios/")!
    static let support = URL(string: "https://shcherbynaapp-ctrl.github.io/PDR-Test-ios/support/")!
    static let privacy = URL(string: "https://shcherbynaapp-ctrl.github.io/PDR-Test-ios/privacy/")!
    static let terms = URL(string: "https://shcherbynaapp-ctrl.github.io/PDR-Test-ios/terms/")!
    /// Apple's standard licence agreement (EULA) for apps without their own.
    static let appleEULA = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    /// Apple ID of the app in App Store Connect (App Information → Apple ID).
    static let appStoreID = "6842195083"
    /// The app's page in the App Store, opened straight at “Write a Review”.
    /// Unlike requestReview(), it always opens, even after the person has
    /// rated or iOS has already shown its rating window 3 times this year.
    static let writeReview = URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review")!
    static let officialSource = URL(string: "https://hsc.gov.ua/")!
}
