import SwiftUI

struct MistakesView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(ProgressStore.self) private var progress

    private var pool: [Question] { DataStore.shared.questions(for: app.category) }
    private var all: [Question] { progress.mistakes(in: pool) }
    private var open: [Question] { all.filter { Access.isOpen($0, premium: store.isPremium) } }

    var body: some View {
        List {
            if all.isEmpty {
                EmptyStateView(symbol: "hand.thumbsup.fill", title: "Помилок немає",
                               text: "Питання, на які ви відповіли неправильно, з'являться тут. Правильна відповідь прибирає питання зі списку.")
                    .listRowBackground(Color.clear)
            } else {
                Section {
                    Button("Пройти помилки (\(open.count))") {
                        app.session = SessionRequest(kind: .mistakes, title: "Мої помилки", questionIds: open.map(\.id))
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
                            app.session = SessionRequest(kind: .mistakes, title: "Мої помилки", questionIds: open.map(\.id),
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
