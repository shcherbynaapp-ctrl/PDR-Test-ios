import Foundation

/// Copy of the app's WidgetSnapshot (PDRTest/Services/WidgetBridge.swift).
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

    static let appGroup = "group.com.ua.pdrtest"

    static func load() -> WidgetSnapshot? {
        guard let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup),
              let data = try? Data(contentsOf: dir.appendingPathComponent("widget.json")) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    static let sample = WidgetSnapshot(
        updated: .now, streak: 5, dailyDoneDay: nil,
        examDate: Calendar.current.date(byAdding: .day, value: 12, to: .now),
        questions: [DailyQuestion(day: Calendar.current.startOfDay(for: .now),
                                  text: "Яким транспортним засобам дозволено рух смугою для маршрутних транспортних засобів?",
                                  options: ["Усім", "Лише маршрутним", "Маршрутним і таксі"], correct: 1,
                                  theme: "Смуга для маршрутних транспортних засобів")])

    func question(on date: Date) -> DailyQuestion? {
        let day = Calendar.current.startOfDay(for: date)
        return questions.first { Calendar.current.isDate($0.day, inSameDayAs: day) } ?? questions.last
    }

    /// Streak as it stands on `date`: it breaks when a whole day was missed.
    func streak(on date: Date) -> Int {
        let cal = Calendar.current
        let today = cal.startOfDay(for: date)
        let lastDone = dailyDoneDay ?? cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: updated))!
        let gap = cal.dateComponents([.day], from: lastDone, to: today).day ?? 0
        return gap <= 1 ? streak : 0
    }

    func doneToday(on date: Date) -> Bool {
        guard let dailyDoneDay else { return false }
        return Calendar.current.isDate(dailyDoneDay, inSameDayAs: date)
    }

    func daysToExam(from date: Date) -> Int? {
        guard let examDate else { return nil }
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: date), to: cal.startOfDay(for: examDate)).day ?? 0
        return days >= 0 ? days : nil
    }
}
