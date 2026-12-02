import Foundation

/// What the free version opens. Premium opens everything.
///
/// Free: the first two themes fully, the first 10 questions of every other
/// theme (half of a theme that has 10 or fewer), the ПДР text and road signs,
/// one practice exam, mistakes among the open questions.
enum Access {
    static let fullyFreeSections: Set<String> = ["1", "2"]
    static let freePerSection = 10
    static let freeExams = 1

    static func freeCount(sectionId: String, total: Int) -> Int {
        if fullyFreeSections.contains(sectionId) { return total }
        if total <= freePerSection { return max(1, total / 2) }
        return freePerSection
    }

    /// Ids of the questions the free version opens.
    static let freeIds: Set<String> = {
        var ids = Set<String>()
        for (sectionId, questions) in DataStore.shared.questionsBySection {
            questions.prefix(freeCount(sectionId: sectionId, total: questions.count)).forEach { ids.insert($0.id) }
        }
        return ids
    }()

    static func isOpen(_ q: Question, premium: Bool) -> Bool {
        premium || freeIds.contains(q.id)
    }

    static func openQuestions(in sectionId: String, premium: Bool) -> [Question] {
        let all = DataStore.shared.questionsBySection[sectionId] ?? []
        return premium ? all : Array(all.prefix(freeCount(sectionId: sectionId, total: all.count)))
    }
}

/// Counts started practice exams. Kept in the Keychain as well, so deleting
/// and reinstalling the app does not give a new free exam.
enum ExamAllowance {
    private static let key = "examsStarted"

    static var started: Int {
        max(UserDefaults.standard.integer(forKey: key), Keychain.int(key) ?? 0)
    }

    static func registerStart() {
        let value = started + 1
        UserDefaults.standard.set(value, forKey: key)
        Keychain.set(value, for: key)
    }

    static func canStart(premium: Bool) -> Bool {
        premium || started < Access.freeExams
    }
}
