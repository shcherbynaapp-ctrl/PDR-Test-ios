import SwiftUI

struct Achievement: Identifiable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
    let color: Color
    let current: Int
    let goal: Int

    var done: Bool { current >= goal }
    var fraction: Double { min(1, Double(current) / Double(max(1, goal))) }
}

struct LearnerLevel {
    let index: Int
    let title: String
    let xp: Int
    let from: Int
    let to: Int?

    var fraction: Double {
        guard let to else { return 1 }
        return min(1, Double(xp - from) / Double(max(1, to - from)))
    }
}

/// Levels and achievements, worked out from the progress (nothing extra is stored).
@MainActor
enum Achievements {
    static let levels: [(String, Int)] = [
        ("Новачок", 0),
        ("Учень", 100),
        ("Знавець знаків", 300),
        ("Впевнений учень", 700),
        ("Майже водій", 1_400),
        ("Готовий до іспиту", 2_500),
        ("Водій-ас", 4_000),
    ]

    /// 1 point for a right answer, 10 for a daily challenge, 30 for a passed exam.
    static func xp(_ progress: ProgressStore) -> Int {
        progress.totalRight + progress.daily.count * 10 + progress.exams.filter(\.passed).count * 30
    }

    static func level(_ progress: ProgressStore) -> LearnerLevel {
        let points = xp(progress)
        let index = levels.lastIndex(where: { points >= $0.1 }) ?? 0
        let next = index + 1 < levels.count ? levels[index + 1].1 : nil
        return LearnerLevel(index: index, title: levels[index].0, xp: points, from: levels[index].1, to: next)
    }

    static func list(_ progress: ProgressStore, category: LicenseCategory) -> [Achievement] {
        let pool = DataStore.shared.questions(for: category)
        let learned = progress.learnedCount(in: pool)
        let passed = progress.exams.filter(\.passed)
        let perfect = passed.filter { $0.mistakes == 0 }.count
        var bestRun = 0, run = 0
        for exam in progress.exams {
            run = exam.passed ? run + 1 : 0
            bestRun = max(bestRun, run)
        }
        let masteredThemes = DataStore.shared.sections(for: category).filter { section in
            let qs = DataStore.shared.questionsBySection[section.id] ?? []
            return !qs.isEmpty && progress.learnedCount(in: qs) == qs.count
        }.count
        let fast = passed.filter { $0.duration <= 8 * 60 }.count

        return [
            Achievement(id: "first", title: "Перший крок", detail: "Дайте першу відповідь",
                        symbol: "figure.walk", color: Palette.brand, current: progress.totalAnswers, goal: 1),
            Achievement(id: "a100", title: "Сотня", detail: "100 правильних відповідей",
                        symbol: "100.circle.fill", color: Palette.brand, current: progress.totalRight, goal: 100),
            Achievement(id: "a1000", title: "Тисяча", detail: "1000 правильних відповідей",
                        symbol: "star.circle.fill", color: .purple, current: progress.totalRight, goal: 1000),
            Achievement(id: "half", title: "Половина бази", detail: "Вивчіть половину питань своєї категорії",
                        symbol: "circle.lefthalf.filled", color: .teal, current: learned, goal: max(1, pool.count / 2)),
            Achievement(id: "all", title: "Уся база", detail: "Вивчіть усі питання своєї категорії",
                        symbol: "checkmark.seal.fill", color: Palette.green, current: learned, goal: max(1, pool.count)),
            Achievement(id: "theme", title: "Тема на відмінно", detail: "Вивчіть усі питання однієї теми",
                        symbol: "list.bullet.rectangle.fill", color: Palette.green, current: masteredThemes, goal: 1),
            Achievement(id: "exam1", title: "Перший іспит", detail: "Складіть пробний іспит",
                        symbol: "stopwatch.fill", color: Palette.orange, current: passed.count, goal: 1),
            Achievement(id: "exam3", title: "Тричі поспіль", detail: "Складіть 3 іспити поспіль",
                        symbol: "flag.checkered", color: Palette.orange, current: bestRun, goal: 3),
            Achievement(id: "perfect", title: "Без жодної помилки", detail: "Складіть іспит на 20 з 20",
                        symbol: "crown.fill", color: Palette.yellow, current: perfect, goal: 1),
            Achievement(id: "fast", title: "Блискавка", detail: "Складіть іспит швидше ніж за 8 хвилин",
                        symbol: "bolt.fill", color: Palette.yellow, current: fast, goal: 1),
            Achievement(id: "streak3", title: "Три дні поспіль", detail: "Займайтеся 3 дні поспіль",
                        symbol: "flame.fill", color: Palette.red, current: progress.streakDays, goal: 3),
            Achievement(id: "streak7", title: "Тиждень без пропусків", detail: "Займайтеся 7 днів поспіль",
                        symbol: "flame.fill", color: Palette.red, current: progress.streakDays, goal: 7),
            Achievement(id: "streak30", title: "Місяць дисципліни", detail: "Займайтеся 30 днів поспіль",
                        symbol: "flame.circle.fill", color: Palette.red, current: progress.streakDays, goal: 30),
            Achievement(id: "daily10", title: "Виклик прийнято", detail: "Пройдіть 10 щоденних викликів",
                        symbol: "calendar.badge.checkmark", color: .indigo, current: progress.daily.count, goal: 10),
        ]
    }
}

struct LevelCard: View {
    let level: LearnerLevel

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Palette.brand.opacity(0.14))
                Text("\(level.index + 1)")
                    .font(.title2.weight(.heavy).monospacedDigit())
                    .foregroundStyle(Palette.brand)
            }
            .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 6) {
                Text(level.title).font(.headline)
                ProgressBar(value: level.fraction, height: 6)
                Text(level.to.map { "\(level.xp) з \($0) балів до наступного рівня" } ?? "\(level.xp) балів — найвищий рівень")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
    }
}

struct AchievementsView: View {
    @Environment(AppState.self) private var app
    @Environment(ProgressStore.self) private var progress

    var body: some View {
        let items = Achievements.list(progress, category: app.category)
        ScrollView {
            VStack(spacing: 16) {
                LevelCard(level: Achievements.level(progress))
                Text("Бали: 1 за правильну відповідь, 10 за щоденний виклик, 30 за складений іспит.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(items) { item in
                        VStack(spacing: 8) {
                            Image(systemName: item.symbol)
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundStyle(item.done ? .white : item.color)
                                .frame(width: 58, height: 58)
                                .background(item.done ? item.color : item.color.opacity(0.14), in: Circle())
                            Text(item.title)
                                .font(.subheadline.weight(.bold))
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(item.detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                            if !item.done {
                                ProgressBar(value: item.fraction, color: item.color, height: 5)
                                Text("\(min(item.current, item.goal)) / \(item.goal)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 170, alignment: .top)
                        .card(padding: 12)
                        .opacity(item.done ? 1 : 0.85)
                    }
                }
            }
            .padding()
        }
        .background(Palette.background)
        .navigationTitle("Досягнення")
    }
}
