import Foundation
import Observation
import SwiftUI

/// Where a paywall was opened from (analytics and the paywall's headline).
enum PaywallSource: String, Identifiable {
    case afterFirstExam = "after_first_exam"
    case secondExam = "second_exam"
    case lockedTheme = "locked_theme"
    case lockedFeature = "locked_feature"
    case mistakes
    case explanation
    case settings
    case home

    var id: String { rawValue }
}

/// A paywall request, optionally with the result of the exam that led to it.
struct PaywallRequest: Identifiable {
    let source: PaywallSource
    var exam: ExamRecord?
    var id: String { source.rawValue + (exam?.id.uuidString ?? "") }
}

/// Kinds of study sessions.
enum SessionKind: Hashable {
    case theme(String)
    case mistakes
    case review
    case marathon
    case hard
    case daily
    case custom(String)
}

struct SessionRequest: Identifiable, Hashable {
    let id = UUID()
    let kind: SessionKind
    let title: String
    let questionIds: [String]
    var startIndex = 0
}

@MainActor
@Observable
final class AppState {
    var onboarded: Bool {
        didSet { UserDefaults.standard.set(onboarded, forKey: "onboarded") }
    }
    var category: LicenseCategory {
        didSet { UserDefaults.standard.set(category.rawValue, forKey: "category") }
    }
    var examDate: Date? {
        didSet { UserDefaults.standard.set(examDate?.timeIntervalSince1970, forKey: "examDate") }
    }

    var paywall: PaywallRequest?
    var session: SessionRequest?
    var examRunning = false
    var showReviewPrompt = false
    var selectedTab: Tab = .home

    enum Tab: Hashable { case home, themes, rules, signs, profile }

    init() {
        let d = UserDefaults.standard
        onboarded = d.bool(forKey: "onboarded") || (ScreenshotMode.isOn && ScreenshotMode.scene != "onboarding")
        category = LicenseCategory(rawValue: d.string(forKey: "category") ?? "") ?? .b
        let date = d.double(forKey: "examDate")
        examDate = date > 0 ? Date(timeIntervalSince1970: date) : nil
        if ScreenshotMode.isOn {
            examDate = Calendar.current.date(byAdding: .day, value: 12, to: .now)
        }
    }

    func showPaywall(_ source: PaywallSource, exam: ExamRecord? = nil) {
        paywall = PaywallRequest(source: source, exam: exam)
    }

    var daysToExam: Int? {
        guard let examDate else { return nil }
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: .now), to: cal.startOfDay(for: examDate)).day
    }
}
