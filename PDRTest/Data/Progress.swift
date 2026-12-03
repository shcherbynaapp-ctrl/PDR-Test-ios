import Foundation
import Observation

/// What the learner did with one question. Drives mistakes, spaced repetition
/// and the readiness forecast.
struct QuestionStat: Codable, Hashable {
    var right = 0
    var wrong = 0
    /// Correct answers in a row.
    var streak = 0
    /// Spaced repetition box: 0 = new or just missed, 1…6 = longer and longer gaps.
    var box = 0
    var due: Date?
    var lastAnswerCorrect = false
    var lastSeen: Date?
    /// The last answer took long: the learner was not sure.
    var lastSlow: Bool?
    var lastWrongAt: Date?

    var isMistake: Bool { wrong > 0 && !lastAnswerCorrect }
    var isLearned: Bool { lastAnswerCorrect && streak >= 2 }
    var isDoubtful: Bool { lastSlow == true }

    /// Estimated chance to answer it right at the exam.
    var mastery: Double {
        guard right + wrong > 0 else { return 0.5 }
        if !lastAnswerCorrect { return 0.35 }
        switch streak {
        case 1: return 0.8
        case 2: return 0.92
        default: return 0.97
        }
    }
}

struct ExamRecord: Codable, Identifiable, Hashable {
    enum Ending: String, Codable { case finished, tooManyMistakes, timeUp, abandoned }

    var id = UUID()
    var date: Date
    var category: LicenseCategory
    var questionIds: [String]
    /// Chosen option for each question, nil when skipped.
    var answers: [Int?]
    var duration: TimeInterval
    var ending: Ending

    var mistakes: Int {
        zip(questionIds, answers).filter { id, answer in
            guard let answer, let q = DataStore.shared.questionsById[id] else { return false }
            return answer != q.correctIndex
        }.count
    }
    var correct: Int {
        zip(questionIds, answers).filter { id, answer in
            guard let answer, let q = DataStore.shared.questionsById[id] else { return false }
            return answer == q.correctIndex
        }.count
    }
    var passed: Bool { ending == .finished && mistakes <= ExamRules.maxMistakes && answers.allSatisfy { $0 != nil } }
}

enum ExamRules {
    static let questionCount = 20
    static let duration: TimeInterval = 20 * 60
    static let maxMistakes = 2
}

/// Learner's progress, saved as JSON in Application Support.
@MainActor
@Observable
final class ProgressStore {
    private(set) var stats: [String: QuestionStat] = [:]
    private(set) var exams: [ExamRecord] = []
    var marathonOrder: [String] = []
    var marathonPosition = 0
    private(set) var activeDays: [String] = []
    /// Daily challenge results: day key → correct answers out of 10.
    private(set) var daily: [String: Int] = [:]

    @ObservationIgnored private var saveTask: Task<Void, Never>?
    private let fileURL: URL
    private let persists: Bool

    private struct Snapshot: Codable {
        var stats: [String: QuestionStat]
        var exams: [ExamRecord]
        var marathonOrder: [String]
        var marathonPosition: Int
        var activeDays: [String]?
        var daily: [String: Int]?
    }

    /// An answer that took longer than this counts as a doubtful one.
    static let slowAnswer: TimeInterval = 25

    /// Spaced repetition gaps for boxes 1…6.
    private static let gaps: [TimeInterval] = [1, 3, 7, 14, 30, 60].map { $0 * 86_400 }

    init(persists: Bool = true) {
        self.persists = persists
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("progress.json")
        guard persists, let data = try? Data(contentsOf: fileURL),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        stats = snapshot.stats
        exams = snapshot.exams
        marathonOrder = snapshot.marathonOrder
        marathonPosition = snapshot.marathonPosition
        activeDays = snapshot.activeDays ?? []
        daily = snapshot.daily ?? [:]
    }

    func stat(_ id: String) -> QuestionStat? { stats[id] }

    func record(_ question: Question, correct: Bool, seconds: TimeInterval? = nil, at date: Date = .now) {
        var s = stats[question.id] ?? QuestionStat()
        if correct {
            s.right += 1
            s.streak += 1
            s.box = min(s.box + 1, Self.gaps.count)
            s.due = date.addingTimeInterval(Self.gaps[s.box - 1])
        } else {
            s.wrong += 1
            s.streak = 0
            s.box = 0
            s.due = date.addingTimeInterval(10 * 60)
            s.lastWrongAt = date
        }
        if let seconds { s.lastSlow = seconds >= Self.slowAnswer }
        s.lastAnswerCorrect = correct
        s.lastSeen = date
        stats[question.id] = s
        markActive(date)
        scheduleSave()
    }

    func add(_ exam: ExamRecord) {
        exams.append(exam)
        scheduleSave()
    }

    func reset() {
        stats = [:]
        exams = []
        marathonOrder = []
        marathonPosition = 0
        activeDays = []
        daily = [:]
        scheduleSave()
    }

    // MARK: Daily challenge

    static let dailySize = 10

    /// Ten questions of the day: the same for the whole day, new every day.
    func dailyQuestionIds(pool: [Question], date: Date = .now) -> [String] {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        var rng = SeededGenerator(seed: UInt64(day) &* 7919)
        return Array(pool.map(\.id).sorted().shuffled(using: &rng).prefix(Self.dailySize))
    }

    var dailyDoneToday: Bool { daily[Self.key(.now)] != nil }
    var dailyScoreToday: Int? { daily[Self.key(.now)] }

    func recordDaily(score: Int) {
        let key = Self.key(.now)
        daily[key] = max(score, daily[key] ?? 0)
        markActive(.now)
        scheduleSave()
    }

    /// Days in a row with the daily challenge done.
    var dailyStreak: Int { Self.streak(in: Set(daily.keys)) }

    // MARK: Extra queries

    func weekMistakes(in pool: [Question], now: Date = .now) -> [Question] {
        let from = now.addingTimeInterval(-7 * 86_400)
        return pool.filter { (stats[$0.id]?.lastWrongAt ?? .distantPast) >= from }
            .sorted { (stats[$0.id]?.lastWrongAt ?? .distantPast) > (stats[$1.id]?.lastWrongAt ?? .distantPast) }
    }

    func doubtful(in pool: [Question]) -> [Question] {
        pool.filter { stats[$0.id]?.isDoubtful == true }
    }

    var totalRight: Int { stats.values.reduce(0) { $0 + $1.right } }
    var totalAnswers: Int { stats.values.reduce(0) { $0 + $1.right + $1.wrong } }

    /// Questions answered for the first time or again in the last 7 days, per day.
    func recentPace(now: Date = .now) -> Double {
        let from = now.addingTimeInterval(-7 * 86_400)
        let count = stats.values.filter { ($0.lastSeen ?? .distantPast) >= from }.count
        return Double(count) / 7
    }

    func saveMarathon() { scheduleSave() }

    // MARK: Queries

    func mistakes(in pool: [Question]) -> [Question] {
        pool.filter { stats[$0.id]?.isMistake == true }
            .sorted { (stats[$0.id]?.lastSeen ?? .distantPast) > (stats[$1.id]?.lastSeen ?? .distantPast) }
    }

    func due(in pool: [Question], now: Date = .now) -> [Question] {
        pool.filter { q in
            guard let s = stats[q.id], let due = s.due else { return false }
            return due <= now
        }.sorted { (stats[$0.id]?.due ?? .distantPast) < (stats[$1.id]?.due ?? .distantPast) }
    }

    func answeredCount(in pool: [Question]) -> Int {
        pool.filter { stats[$0.id] != nil }.count
    }

    func learnedCount(in pool: [Question]) -> Int {
        pool.filter { stats[$0.id]?.isLearned == true }.count
    }

    func accuracy(in pool: [Question]) -> Double? {
        var right = 0, total = 0
        for q in pool {
            if let s = stats[q.id] { right += s.right; total += s.right + s.wrong }
        }
        return total == 0 ? nil : Double(right) / Double(total)
    }

    var streakDays: Int { Self.streak(in: Set(activeDays)) }

    /// Days in a row up to today (or up to yesterday when today is not done yet).
    static func streak(in set: Set<String>) -> Int {
        let cal = Calendar.current
        var day = cal.startOfDay(for: .now)
        if !set.contains(Self.key(day)) { day = cal.date(byAdding: .day, value: -1, to: day)! }
        var count = 0
        while set.contains(Self.key(day)) {
            count += 1
            day = cal.date(byAdding: .day, value: -1, to: day)!
        }
        return count
    }

    func answeredToday() -> Int {
        let start = Calendar.current.startOfDay(for: .now)
        return stats.values.filter { ($0.lastSeen ?? .distantPast) >= start }.count
    }

    // MARK: Saving

    private func markActive(_ date: Date) {
        let key = Self.key(date)
        if activeDays.last != key {
            activeDays.append(key)
            if activeDays.count > 400 { activeDays.removeFirst(activeDays.count - 400) }
        }
    }

    static func key(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(c.year!)-\(c.month!)-\(c.day!)"
    }

    private func scheduleSave() {
        guard persists else { return }
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        guard persists else { return }
        if let data = encoded() {
            try? data.write(to: fileURL, options: .atomic)
            onSaved?(data)
        }
    }

    // MARK: Sync (iCloud)

    /// Called after every save with the saved JSON (iCloud sync).
    @ObservationIgnored var onSaved: ((Data) -> Void)?

    func encoded() -> Data? {
        let snapshot = Snapshot(stats: stats, exams: exams, marathonOrder: marathonOrder,
                                marathonPosition: marathonPosition, activeDays: activeDays, daily: daily)
        return try? JSONEncoder().encode(snapshot)
    }

    /// Merges progress from another device: the newer answer wins for each question.
    /// Returns true when anything changed.
    @discardableResult
    func merge(_ data: Data) -> Bool {
        guard let other = try? JSONDecoder().decode(Snapshot.self, from: data) else { return false }
        var changed = false
        for (id, theirs) in other.stats {
            let mine = stats[id]
            if mine == nil || (theirs.lastSeen ?? .distantPast) > (mine?.lastSeen ?? .distantPast) {
                if mine != theirs {
                    stats[id] = theirs
                    changed = true
                }
            }
        }
        let known = Set(exams.map(\.id))
        let newExams = other.exams.filter { !known.contains($0.id) }
        if !newExams.isEmpty {
            exams = (exams + newExams).sorted { $0.date < $1.date }
            changed = true
        }
        let days = Set(activeDays).union(other.activeDays ?? [])
        if days.count != activeDays.count {
            activeDays = days.sorted { Self.dayOrder($0) < Self.dayOrder($1) }
            changed = true
        }
        for (day, score) in other.daily ?? [:] where score > (daily[day] ?? -1) {
            daily[day] = score
            changed = true
        }
        if changed { scheduleSave() }
        return changed
    }

    /// "2026-3-7" → 20260307, to sort day keys.
    private static func dayOrder(_ key: String) -> Int {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return 0 }
        return parts[0] * 10_000 + parts[1] * 100 + parts[2]
    }

    /// Demo progress for App Store screenshots.
    func seedDemo(pool: [Question]) {
        var rng = SeededGenerator(seed: 7)
        // A learner who is almost ready: nearly all questions seen, most of
        // them answered right several times in a row (pass chance about 85%).
        for (index, q) in pool.enumerated() where index % 33 != 32 {
            let correct = Double.random(in: 0...1, using: &rng) < 0.96
            var s = QuestionStat()
            s.right = correct ? 3 : 1
            s.wrong = correct ? 0 : 1
            s.streak = correct ? 3 : 0
            s.box = correct ? 3 : 0
            s.lastAnswerCorrect = correct
            s.lastSeen = .now.addingTimeInterval(-Double(index) * 300)
            s.due = .now.addingTimeInterval(correct ? 86_400 * 2 : -60)
            stats[q.id] = s
        }
        let cal = Calendar.current
        activeDays = (0..<9).reversed().map { Self.key(cal.date(byAdding: .day, value: -$0, to: .now)!) }
        for d in 1..<6 { daily[Self.key(cal.date(byAdding: .day, value: -d, to: .now)!)] = 8 + d % 3 }
    }
}

/// Small deterministic random generator (screenshots, stable shuffles).
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
