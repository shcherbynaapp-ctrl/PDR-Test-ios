import SwiftUI

/// Look of the app: follows the system or is fixed to light or dark.
enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Як у системі"
        case .light: return "Світла"
        case .dark: return "Темна"
        }
    }

    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// Text size on top of the system setting.
enum TextSizeMode: String, CaseIterable, Identifiable {
    case system, large, huge
    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Як у системі"
        case .large: return "Великий"
        case .huge: return "Дуже великий"
        }
    }
}

enum PrefKeys {
    static let appearance = "appearance"
    static let textSize = "textSize"
    /// Practice: show the right answer at once (true) or only at the end, like at the exam.
    static let instantAnswers = "instantAnswers"
    /// Exam: the service-centre style screen (Premium).
    static let centreStyle = "centreStyle"
}

/// Applies the chosen appearance and text size to the whole app.
struct AppearanceModifier: ViewModifier {
    @AppStorage(PrefKeys.appearance) private var appearance = AppearanceMode.system.rawValue
    @AppStorage(PrefKeys.textSize) private var textSize = TextSizeMode.system.rawValue

    func body(content: Content) -> some View {
        let mode = AppearanceMode(rawValue: appearance) ?? .system
        let size = TextSizeMode(rawValue: textSize) ?? .system
        Group {
            switch size {
            case .system: content
            case .large: content.dynamicTypeSize(.xLarge ... .accessibility5)
            case .huge: content.dynamicTypeSize(.xxxLarge ... .accessibility5)
            }
        }
        .preferredColorScheme(mode.scheme)
    }
}

extension View {
    func appAppearance() -> some View { modifier(AppearanceModifier()) }
}
