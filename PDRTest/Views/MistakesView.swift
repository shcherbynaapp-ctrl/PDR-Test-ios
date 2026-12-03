import SwiftUI

struct MistakesView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case all, week, doubtful
        var id: String { rawValue }
        var title: String {
            switch self {
            case .all: return "Усі"
            case .week: return "За тиждень"
            case .doubtful: return "Сумнівні"
            }
        }
    }

    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(ProgressStore.self) private var progress
    @State private var mode: Mode = .all

    private var pool: [Question] { DataStore.shared.questions(for: app.category) }
    private var all: [Question] {
        switch mode {
        case .all: return progress.mistakes(in: pool)
        case .week: return progress.weekMistakes(in: pool)
        case .doubtful: return progress.doubtful(in: pool)
        }
    }
    private var open: [Question] { all.filter { Access.isOpen($0, premium: store.isPremium) } }
    private var title: String {
        switch mode {
        case .all: return "Мої помилки"
        case .week: return "Помилки за тиждень"
        case .doubtful: return "Сумнівні питання"
        }
    }

    var body: some View {
        List {
            Section {
                Picker("Добірка", selection: $mode) {
                    ForEach(Mode.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            if mode != .all && !store.isPremium {
                Section {
                    LockedCard(title: mode == .week ? "Помилки за останні 7 днів" : "Питання, де ви сумнівалися",
                               text: mode == .week ? "Свіжі помилки — те, що варто повторити насамперед."
                                                   : "Питання, на які ви відповідали довше \(Int(ProgressStore.slowAnswer)) секунд, навіть якщо правильно.") {
                        app.showPaywall(.mistakes)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            } else if all.isEmpty {
                EmptyStateView(symbol: "hand.thumbsup.fill", title: mode == .doubtful ? "Сумнівних немає" : "Помилок немає",
                               text: emptyText)
                    .listRowBackground(Color.clear)
            } else {
                Section {
                    Button("Пройти (\(open.count))") {
                        app.session = SessionRequest(kind: .mistakes, title: title, questionIds: open.map(\.id))
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .disabled(open.isEmpty)
                }
                let locked = all.count - open.count
                if locked > 0 {
                    Section {
                        LockedCard(title: "Ще \(locked) \(Plural.mistakes(locked)) у закритих питаннях",
                                   text: "Помилки з іспиту в питаннях, що відкриваються в Преміум.") {
                            app.showPaywall(.mistakes)
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                }
                Section("Питання") {
                    ForEach(open) { q in
                        Button {
                            app.session = SessionRequest(kind: .mistakes, title: title, questionIds: open.map(\.id),
                                                         startIndex: open.firstIndex(of: q) ?? 0)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(q.text).font(.subheadline).foregroundStyle(.primary).lineLimit(3)
                                Text(DataStore.shared.sectionsById[q.sectionId]?.name ?? "")
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
        }
        .navigationTitle("Мої помилки")
    }

    private var emptyText: String {
        switch mode {
        case .all: return "Питання, на які ви відповіли неправильно, з'являться тут. Правильна відповідь прибирає питання зі списку."
        case .week: return "За останні 7 днів помилок не було. Так тримати!"
        case .doubtful: return "Тут з'являться питання, на які ви відповідали довше \(Int(ProgressStore.slowAnswer)) секунд."
        }
    }
}

struct ReviewHubView: View {
    @Environment(AppState.self) private var app
    @Environment(ProgressStore.self) private var progress

    private var pool: [Question] { DataStore.shared.questions(for: app.category) }

    var body: some View {
        let due = progress.due(in: pool)
        let next = pool.compactMap { progress.stat($0.id)?.due }.filter { $0 > .now }.min()
        ScrollView {
            VStack(spacing: 18) {
                EmptyStateView(symbol: "brain.head.profile",
                               title: due.isEmpty ? "На сьогодні все повторено" : "\(due.count) \(Plural.questions(due.count)) на повторення",
                               text: "Кожне питання повертається через 1, 3, 7, 14, 30 і 60 днів після правильної відповіді, а після помилки — одразу. Так знання залишаються до дня іспиту.")
                if !due.isEmpty {
                    Button("Почати повторення") {
                        app.session = SessionRequest(kind: .review, title: "Повторення", questionIds: due.prefix(50).map(\.id))
                    }
                    .buttonStyle(PrimaryButtonStyle())
                } else if let next {
                    Text("Наступне повторення: \(next.formatted(.relative(presentation: .named)))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                HStack {
                    StatPill(value: "\(progress.answeredCount(in: pool))", label: "розпочато")
                    StatPill(value: "\(progress.learnedCount(in: pool))", label: "вивчено", color: Palette.green)
                    StatPill(value: "\(pool.count)", label: "усього")
                }
                .card()
            }
            .padding()
        }
        .background(Palette.background)
        .navigationTitle("Повторення")
        .navigationBarTitleDisplayMode(.inline)
    }
}
