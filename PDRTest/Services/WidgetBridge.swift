import Foundation
import WidgetKit

/// What the home and lock screen widgets show. The same struct is in the
/// widget extension (PDRTestWidgets/WidgetSnapshot.swift); keep them in step.
struct WidgetSnapshot: Codable {
    struct DailyQuestion: Codable {
        var day: Date
        var text: String
        var options: [String]
        var correct: Int
        var theme: String
    }

    var updated: Date
    var streak: Int
    var dailyDoneDay: Date?
    var examDate: Date?
    var questions: [DailyQuestion]
}

/// Writes the snapshot into the shared App Group container and refreshes the widgets.
@MainActor
enum WidgetBridge {
    static let appGroup = "group.com.ua.pdrtest"
    static let fileName = "widget.json"

    static func update(progress: ProgressStore, category: LicenseCategory, premium: Bool, examDate: Date?) {
        guard !ScreenshotMode.isOn,
              let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) else { return }
        let pool = DataStore.shared.questions(for: category).filter { Access.isOpen($0, premium: premium) }
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        var questions: [WidgetSnapshot.DailyQuestion] = []
        for offset in 0..<7 {
            guard let day = cal.date(byAdding: .day, value: offset, to: today) else { continue }
            let ids = progress.dailyQuestionIds(pool: pool, date: day)
            let candidates = ids.compactMap { DataStore.shared.questionsById[$0] }
            guard let q = candidates.first(where: { $0.images.isEmpty && $0.text.count < 220 }) ?? candidates.first else { continue }
            questions.append(.init(day: day, text: q.text, options: q.options, correct: q.correctIndex,
                                   theme: DataStore.shared.sectionsById[q.sectionId]?.name ?? ""))
        }
        let snapshot = WidgetSnapshot(updated: .now, streak: progress.dailyStreak,
                                      dailyDoneDay: progress.dailyDoneToday ? today : nil,
                                      examDate: examDate, questions: questions)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: dir.appendingPathComponent(fileName), options: .atomic)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
