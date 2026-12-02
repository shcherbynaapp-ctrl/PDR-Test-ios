import SwiftUI

struct TopicsView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(ProgressStore.self) private var progress
    @State private var search = ""

    private var sections: [ExamSection] { DataStore.shared.sections(for: app.category) }

    var body: some View {
        NavigationStack {
            List {
                if !search.isEmpty {
                    searchResults
                } else {
                    ForEach(ThemeGroup.allCases) { group in
                        let items = sections.filter { $0.group == group }
                        if !items.isEmpty {
                            Section(group == .category ? "Категорія \(app.category.label)" : group.title) {
                                ForEach(items) { section in
                                    NavigationLink(value: section) { TopicRow(section: section) }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Теми")
            .searchable(text: $search, prompt: "Пошук питання")
            .navigationDestination(for: ExamSection.self) { TopicDetailView(section: $0) }
        }
    }

    @ViewBuilder
    private var searchResults: some View {
        let words = search.lowercased().split(separator: " ").map(String.init)
        let found = DataStore.shared.questions(for: app.category).filter { q in
            let text = (q.text + " " + q.options.joined(separator: " ")).lowercased()
            return words.allSatisfy { text.contains($0) }
        }.prefix(100)
        if found.isEmpty {
            Text("Нічого не знайдено").foregroundStyle(.secondary)
        }
        ForEach(Array(found)) { q in
            let open = Access.isOpen(q, premium: store.isPremium)
            Button {
                if open {
                    app.session = SessionRequest(kind: .custom("search"), title: "Пошук", questionIds: [q.id])
                } else {
                    app.showPaywall(.lockedTheme)
                }
            } label: {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(q.text).font(.subheadline).foregroundStyle(.primary).lineLimit(3)
                        Text(DataStore.shared.sectionsById[q.sectionId]?.name ?? "")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    if !open { Image(systemName: "lock.fill").foregroundStyle(.secondary) }
                }
            }
        }
    }
}

struct TopicRow: View {
    let section: ExamSection
    @Environment(Store.self) private var store
    @Environment(ProgressStore.self) private var progress

    var body: some View {
        let all = DataStore.shared.questionsBySection[section.id] ?? []
        let learned = progress.learnedCount(in: all)
        let free = Access.freeCount(sectionId: section.id, total: all.count)
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(section.name)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Text("\(learned)/\(all.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    ProgressBar(value: Double(learned) / Double(max(1, all.count)),
                                color: learned == all.count ? Palette.green : Palette.brand, height: 5)
                }
            }
            if !store.isPremium && free < all.count {
                VStack(spacing: 2) {
                    Image(systemName: "lock.open.fill").font(.caption)
                    Text("\(free) з \(all.count)").font(.caption2.monospacedDigit())
                }
                .foregroundStyle(.secondary)
                .frame(minWidth: 48)
            }
        }
        .padding(.vertical, 4)
    }
}

struct TopicDetailView: View {
    let section: ExamSection

    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(ProgressStore.self) private var progress

    private var all: [Question] { DataStore.shared.questionsBySection[section.id] ?? [] }
    private var open: [Question] { Access.openQuestions(in: section.id, premium: store.isPremium) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                actions
                if open.count < all.count { lockedBanner }
                grid
                legend
            }
            .padding()
        }
        .background(Palette.background)
        .navigationTitle("Тема \(section.id)")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { AppAnalytics.log("theme_open", ["section": section.id]) }
    }

    private var header: some View {
        let learned = progress.learnedCount(in: all)
        let mistakes = progress.mistakes(in: all).count
        return VStack(alignment: .leading, spacing: 12) {
            Text(section.name).font(.title2.weight(.bold)).fixedSize(horizontal: false, vertical: true)
            ProgressBar(value: Double(learned) / Double(max(1, all.count)), color: Palette.green)
            HStack {
                StatPill(value: "\(all.count)", label: Plural.questions(all.count))
                StatPill(value: "\(learned)", label: "вивчено", color: Palette.green)
                StatPill(value: "\(mistakes)", label: Plural.mistakes(mistakes), color: Palette.red)
            }
        }
        .card()
    }

    private var actions: some View {
        let unsolved = open.filter { progress.stat($0.id)?.isLearned != true }
        return VStack(spacing: 10) {
            Button(unsolved.count == open.count ? "Почати тему" : "Продовжити (\(unsolved.count))") {
                let list = unsolved.isEmpty ? open : unsolved
                app.session = SessionRequest(kind: .theme(section.id), title: section.name, questionIds: list.map(\.id))
            }
            .buttonStyle(PrimaryButtonStyle())
            if unsolved.count != open.count {
                Button("Пройти всю тему заново") {
                    app.session = SessionRequest(kind: .theme(section.id), title: section.name, questionIds: open.map(\.id))
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    private var lockedBanner: some View {
        LockedCard(title: "Відкрито \(open.count) з \(all.count) \(Plural.questions(all.count))",
                   text: "Решта питань теми — у Premium.") {
            app.showPaywall(.lockedTheme)
        }
    }

    private var grid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 46), spacing: 8)], spacing: 8) {
            ForEach(Array(all.enumerated()), id: \.element.id) { index, q in
                let isOpen = index < open.count
                Button {
                    if isOpen {
                        app.session = SessionRequest(kind: .theme(section.id), title: section.name,
                                                     questionIds: open.map(\.id), startIndex: index)
                    } else {
                        app.showPaywall(.lockedTheme)
                    }
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous).fill(color(for: q, open: isOpen))
                        if isOpen {
                            Text("\(q.number)")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(progress.stat(q.id) == nil ? Color.primary : .white)
                                .minimumScaleFactor(0.6)
                        } else {
                            Image(systemName: "lock.fill").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .frame(height: 46)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(isOpen ? "Питання \(q.number)" : "Питання \(q.number), закрите")
            }
        }
    }

    private func color(for q: Question, open: Bool) -> Color {
        guard open else { return Palette.elevated }
        guard let s = progress.stat(q.id) else { return Palette.card }
        return s.lastAnswerCorrect ? Palette.green : Palette.red
    }

    private var legend: some View {
        HStack(spacing: 14) {
            legendItem(Palette.green, "правильно")
            legendItem(Palette.red, "помилка")
            legendItem(Palette.card, "нове")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private func legendItem(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 12, height: 12)
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(.secondary.opacity(0.3)))
            Text(text)
        }
    }
}
