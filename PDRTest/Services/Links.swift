import Foundation

/// Public pages of the app (GitHub Pages), also used in App Store Connect.
enum Links {
    static let site = URL(string: "https://shcherbynaapp-ctrl.github.io/PDR-Test-ios/")!
    static let support = URL(string: "https://shcherbynaapp-ctrl.github.io/PDR-Test-ios/support/")!
    static let privacy = URL(string: "https://shcherbynaapp-ctrl.github.io/PDR-Test-ios/privacy/")!
    static let terms = URL(string: "https://shcherbynaapp-ctrl.github.io/PDR-Test-ios/terms/")!
    /// Apple's standard licence agreement (EULA) for apps without their own.
    static let appleEULA = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let officialSource = URL(string: "https://hsc.gov.ua/")!
}
