import Foundation
import UIKit

/// Loads the offline data bundle (questions, ПДР text, road signs, pictures).
final class DataStore {
    static let shared = DataStore()

    let bank: QuestionBank
    let rules: RulesBook
    let signs: SignBook

    let questionsById: [String: Question]
    let sectionsById: [String: ExamSection]
    /// Questions of each section in official order.
    let questionsBySection: [String: [Question]]
    let pointsById: [String: RulePoint]
    let sectionOfPoint: [String: RuleSection]
    let signsById: [String: RoadSign]

    private let root: URL
    private let imageCache = NSCache<NSString, UIImage>()

    private init() {
        guard let root = Bundle.main.url(forResource: "PDRData", withExtension: "bundle") else {
            fatalError("PDRData.bundle is missing from the app")
        }
        self.root = root
        func load<T: Decodable>(_ name: String) -> T {
            guard let data = try? Data(contentsOf: root.appendingPathComponent(name + ".json")),
                  let value = try? JSONDecoder().decode(T.self, from: data) else {
                fatalError("Cannot read \(name).json")
            }
            return value
        }
        bank = load("bank")
        rules = load("rules")
        signs = load("signs")

        questionsById = Dictionary(uniqueKeysWithValues: bank.questions.map { ($0.id, $0) })
        sectionsById = Dictionary(uniqueKeysWithValues: bank.sections.map { ($0.id, $0) })
        questionsBySection = Dictionary(grouping: bank.questions, by: \.sectionId)
            .mapValues { $0.sorted { $0.number < $1.number } }
        var points: [String: RulePoint] = [:]
        var owners: [String: RuleSection] = [:]
        for section in rules.sections {
            for point in section.points {
                points[point.n] = point
                owners[point.n] = section
            }
        }
        pointsById = points
        sectionOfPoint = owners
        signsById = Dictionary(signs.groups.flatMap(\.signs).map { ($0.n, $0) }, uniquingKeysWith: { a, _ in a })
        imageCache.countLimit = 120
    }

    // MARK: Category views

    func sections(for category: LicenseCategory) -> [ExamSection] {
        bank.sections.filter { category.includes(major: $0.major) && !(questionsBySection[$0.id] ?? []).isEmpty }
    }

    func questions(for category: LicenseCategory) -> [Question] {
        bank.questions.filter { category.includes(major: $0.major) }
    }

    func ruleSection(number: Int) -> RuleSection? {
        rules.sections.first { $0.n == number }
    }

    // MARK: Pictures

    func questionImage(_ name: String) -> UIImage? {
        image(at: "q/" + name)
    }

    func signImage(_ number: String) -> UIImage? {
        image(at: "s/" + number + ".png")
    }

    private func image(at path: String) -> UIImage? {
        if let cached = imageCache.object(forKey: path as NSString) { return cached }
        guard let image = UIImage(contentsOfFile: root.appendingPathComponent(path).path) else { return nil }
        imageCache.setObject(image, forKey: path as NSString)
        return image
    }
}
