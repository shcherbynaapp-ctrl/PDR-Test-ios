import SwiftUI

/// Search across all questions, the ПДР text and road signs, offline.
struct SearchView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @State private var query = ""
    @State private var results = SearchResults()
    @State private var openPoint: RulePoint?
    @State private var openSign: RoadSign?
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        List {
            if query.trimmingCharacters(in: .whitespaces).count < 2 {
                Section {
                    Text("Введіть щонайменше 2 літери: слово з питання, пункт ПДР (наприклад 16.12) або номер знака.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else if results.isEmpty {
                EmptyStateView(symbol: "magnifyingglass", title: "Нічого не знайдено",
                               text: "Спробуйте інше слово або коротшу форму слова.")
                    .listRowBackground(Color.clear)
            } else {
                if !results.signs.isEmpty {
                    Section("Знаки (\(results.signs.count))") {
                        ForEach(results.signs.prefix(20)) { sign in
                            Button { openSign = sign } label: {
                                HStack(spacing: 12) {
                                    SignImageView(number: sign.n, size: 40)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(sign.number).font(.caption.weight(.bold)).foregroundStyle(Palette.brand)
                                        Text(sign.name).foregroundStyle(.primary).lineLimit(2)
                                    }
                                }
                            }
                        }
                    }
                }
                if !results.points.isEmpty {
                    Section("ПДР (\(results.points.count))") {
                        ForEach(results.points.prefix(30)) { point in
                            Button { openPoint = point } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Пункт \(point.n)").font(.caption.weight(.bold)).foregroundStyle(Palette.brand)
                                    Text(point.plainText).font(.subheadline).foregroundStyle(.primary).lineLimit(3)
                                }
                            }
                        }
                    }
                }
                if !results.questions.isEmpty {
                    Section("Питання (\(results.questions.count))") {
                        ForEach(results.questions.prefix(60)) { q in
                            let open = Access.isOpen(q, premium: store.isPremium)
                            Button { openQuestion(q, open: open) } label: {
                                HStack(alignment: .top, spacing: 10) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(q.text).font(.subheadline).foregroundStyle(.primary).lineLimit(3)
                                        Text(DataStore.shared.sectionsById[q.sectionId]?.name ?? "")
                                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer(minLength: 4)
                                    if !open { Image(systemName: "lock.fill").foregroundStyle(Palette.orange) }
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Пошук")
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Слово, пункт ПДР або знак")
        .onChange(of: query) { _, value in schedule(value) }
        .sheet(item: $openPoint) { point in NavigationStack { RulePointView(point: point) } }
        .sheet(item: $openSign) { SignDetailView(sign: $0) }
    }

    private func schedule(_ value: String) {
        searchTask?.cancel()
        let category = app.category
        searchTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            let found = await Task.detached(priority: .userInitiated) {
                SearchIndex.shared.search(value, category: category)
            }.value
            guard !Task.isCancelled else { return }
            results = found
        }
    }

    private func openQuestion(_ q: Question, open: Bool) {
        guard open else {
            app.showPaywall(.lockedTheme)
            return
        }
        let openIds = results.questions.filter { Access.isOpen($0, premium: store.isPremium) }.map(\.id)
        app.session = SessionRequest(kind: .custom("search"), title: "Пошук", questionIds: openIds,
                                     startIndex: openIds.firstIndex(of: q.id) ?? 0)
    }
}

struct SearchResults {
    var questions: [Question] = []
    var points: [RulePoint] = []
    var signs: [RoadSign] = []
    var isEmpty: Bool { questions.isEmpty && points.isEmpty && signs.isEmpty }
}

/// Lower-cased texts, built once.
final class SearchIndex: @unchecked Sendable {
    static let shared = SearchIndex()

    private let questions: [(Question, String)]
    private let points: [(RulePoint, String)]
    private let signs: [(RoadSign, String)]

    private init() {
        let data = DataStore.shared
        questions = data.bank.questions.map { q in
            (q, (q.text + " " + q.options.joined(separator: " ")).lowercased())
        }
        points = data.rules.sections.flatMap(\.points).map { ($0, $0.plainText.lowercased()) }
        signs = data.signs.groups.flatMap(\.signs).map { ($0, ($0.n + " " + $0.name).lowercased()) }
    }

    func search(_ text: String, category: LicenseCategory) -> SearchResults {
        let q = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return SearchResults() }
        let words = q.split(separator: " ").map(String.init)
        func matches(_ haystack: String) -> Bool { words.allSatisfy { haystack.contains($0) } }
        let isNumber = q.allSatisfy { $0.isNumber || $0 == "." }
        var result = SearchResults()
        result.signs = signs.filter { isNumber ? $0.0.n.hasPrefix(q) : matches($0.1) }.map { $0.0 }
        result.points = points.filter { isNumber ? ($0.0.n == q || $0.0.n.hasPrefix(q + ".")) : matches($0.1) }.map { $0.0 }
        result.questions = questions.filter { category.includes(major: $0.0.major) && (isNumber ? $0.0.rulePoint == q : matches($0.1)) }
            .map { $0.0 }
        return result
    }
}
