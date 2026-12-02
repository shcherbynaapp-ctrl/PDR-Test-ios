import Foundation

/// One official exam question (ГСЦ МВС base).
struct Question: Decodable, Identifiable, Hashable {
    let id: String
    /// Section id, e.g. "14" or "16.2".
    let s: String
    let n: Int
    let t: String
    let o: [String]
    let c: Int
    let i: [String]?
    /// The ПДР point that best matches the question, e.g. "14.2".
    let r: String?
    let h: Int?

    var sectionId: String { s }
    var number: Int { n }
    var text: String { t }
    var options: [String] { o }
    var correctIndex: Int { c }
    var images: [String] { i ?? [] }
    var rulePoint: String? { r }
    var isHard: Bool { h == 1 }
    var major: Int { Int(s.split(separator: ".").first ?? "0") ?? 0 }
}

struct ExamSection: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    var major: Int { Int(id.split(separator: ".").first ?? "0") ?? 0 }

    /// Group the section belongs to in the list of themes.
    var group: ThemeGroup {
        switch major {
        case 33, 34: return .signs
        case 35: return .safety
        case 36...39: return .other
        case 40...: return .category
        default: return .rules
        }
    }
}

enum ThemeGroup: Int, CaseIterable, Identifiable {
    case rules, signs, safety, other, category
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .rules: return "Правила дорожнього руху"
        case .signs: return "Знаки і розмітка"
        case .safety: return "Безпечне водіння"
        case .other: return "Домедична допомога, право, етика"
        case .category: return "Питання вашої категорії"
        }
    }
}

struct QuestionBank: Decodable {
    let source: String
    let sections: [ExamSection]
    let questions: [Question]
}

// MARK: - ПДР text

struct RuleBlock: Decodable, Hashable {
    /// "p" paragraph, "li" list item, "table" rows separated by newlines, cells by " | ".
    let t: String
    let x: String
    let l: String?
    /// Road signs mentioned in the block.
    let s: [String]?
}

struct RulePoint: Decodable, Identifiable, Hashable {
    let n: String
    let b: [RuleBlock]
    var id: String { n }
    var plainText: String { b.map(\.x).joined(separator: " ").replacingOccurrences(of: "**", with: "") }
}

struct RuleSection: Decodable, Identifiable, Hashable {
    let n: Int
    let title: String
    let points: [RulePoint]
    var id: Int { n }
}

struct RulesBook: Decodable {
    let edition: String
    let source: String
    let sections: [RuleSection]
}

// MARK: - Road signs

struct RoadSign: Decodable, Identifiable, Hashable {
    let n: String
    let name: String
    let d: [String]
    let p: String
    var id: String { n }
    var number: String { n.replacingOccurrences(of: "-", with: " ") }
}

struct SignGroup: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let signs: [RoadSign]
}

struct SignBook: Decodable {
    let groups: [SignGroup]
}
