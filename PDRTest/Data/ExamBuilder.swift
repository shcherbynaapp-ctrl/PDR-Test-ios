import Foundation

/// Builds a practice exam ticket like the one at the service centre:
/// 20 questions — 10 on the Rules, 4 on safe driving, 4 for the category,
/// 2 on first aid — at most 3 from one section.
enum ExamBuilder {
    struct Bucket {
        let count: Int
        let majors: (Int) -> Bool
    }

    static func buckets(for category: LicenseCategory) -> [Bucket] {
        [
            Bucket(count: 10) { (1...34).contains($0) || [36, 38, 39].contains($0) },
            Bucket(count: 4) { $0 == 35 },
            Bucket(count: 4) { category.extraSections.contains($0) },
            Bucket(count: 2) { $0 == 37 },
        ]
    }

    static func make<G: RandomNumberGenerator>(category: LicenseCategory, using rng: inout G) -> [Question] {
        let all = DataStore.shared.questions(for: category)
        var picked: [Question] = []
        var perSection: [String: Int] = [:]
        for bucket in buckets(for: category) {
            let pool = all.filter { bucket.majors($0.major) }.shuffled(using: &rng)
            var taken = 0
            for q in pool where taken < bucket.count {
                if perSection[q.sectionId, default: 0] >= 3 { continue }
                perSection[q.sectionId, default: 0] += 1
                picked.append(q)
                taken += 1
            }
        }
        // A category with a small pool: fill up from the common sections.
        if picked.count < ExamRules.questionCount {
            let ids = Set(picked.map(\.id))
            picked += all.filter { !ids.contains($0.id) }.shuffled(using: &rng)
                .prefix(ExamRules.questionCount - picked.count)
        }
        return picked
    }

    static func make(category: LicenseCategory) -> [Question] {
        var rng = SystemRandomNumberGenerator()
        return make(category: category, using: &rng)
    }
}

/// Chance to pass the exam now: each exam bucket's average mastery, then the
/// exact probability of at most 2 mistakes among the 20 questions.
@MainActor
enum Readiness {
    /// `masteryBoost` raises every bucket's mean mastery (forecasts).
    static func passChance(progress: ProgressStore, category: LicenseCategory, masteryBoost: Double = 0) -> Double {
        let all = DataStore.shared.questions(for: category)
        var probabilities: [Double] = []
        for bucket in ExamBuilder.buckets(for: category) {
            let pool = all.filter { bucket.majors($0.major) }
            guard !pool.isEmpty else { continue }
            let mean = min(0.97, masteryBoost + pool.reduce(0.0) { $0 + (progress.stat($1.id)?.mastery ?? 0.5) } / Double(pool.count))
            probabilities += Array(repeating: mean, count: bucket.count)
        }
        // dist[k] = probability of k mistakes so far (k ≤ 3, 3 means “3 or more”).
        var dist = [1.0, 0, 0, 0]
        for p in probabilities {
            var next = [0.0, 0, 0, 0]
            for k in 0..<4 {
                next[k] += dist[k] * p
                next[min(k + 1, 3)] += dist[k] * (1 - p)
            }
            dist = next
        }
        return dist[0] + dist[1] + dist[2]
    }

    /// How much of the category's base the learner knows (0…1).
    static func coverage(progress: ProgressStore, category: LicenseCategory) -> Double {
        let all = DataStore.shared.questions(for: category)
        guard !all.isEmpty else { return 0 }
        return Double(progress.learnedCount(in: all)) / Double(all.count)
    }
}
