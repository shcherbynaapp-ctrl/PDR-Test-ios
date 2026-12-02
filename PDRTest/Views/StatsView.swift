import Charts
import SwiftUI

struct StatsView: View {
    @Environment(AppState.self) private var app
    @Environment(ProgressStore.self) private var progress

    private var pool: [Question] { DataStore.shared.questions(for: app.category) }

    private struct ThemeRow: Identifiable {
        let section: ExamSection
        let accuracy: Double?
        let learned: Int
        let total: Int
        var id: String { section.id }
    }

    private var themes: [ThemeRow] {
        DataStore.shared.sections(for: app.category).map { section in
            let qs = DataStore.shared.questionsBySection[section.id] ?? []
            return ThemeRow(section: section, accuracy: progress.accuracy(in: qs),
                            learned: progress.learnedCount(in: qs), total: qs.count)
        }
        .sorted { ($0.accuracy ?? 2) < ($1.accuracy ?? 2) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                overview
                if !progress.exams.isEmpty { examChart }
                themeList
            }
            .padding()
        }
        .background(Palette.background)
        .navigationTitle("Статистика")
    }

    private var overview: some View {
        let chance = Readiness.passChance(progress: progress, category: app.category)
        return VStack(spacing: 16) {
            HStack(spacing: 18) {
                ZStack {
                    ProgressRing(value: chance, lineWidth: 12, color: chance >= 0.8 ? Palette.green : Palette.orange)
                    Text("\(Int((chance * 100).rounded()))%").font(.title2.weight(.bold).monospacedDigit())
                }
                .frame(width: 96, height: 96)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Шанс скласти іспит").font(.headline)
                    Text("Рахується з ваших відповідей на кожне питання й того, як питання розподіляються в білеті.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack {
                StatPill(value: "\(progress.answeredCount(in: pool))", label: "розпочато")
                StatPill(value: "\(progress.learnedCount(in: pool))", label: "вивчено", color: Palette.green)
                StatPill(value: progress.accuracy(in: pool).map { "\(Int(($0 * 100).rounded()))%" } ?? "—", label: "точність")
                StatPill(value: "\(progress.exams.filter(\.passed).count)/\(progress.exams.count)", label: "іспитів складено")
            }
        }
        .card()
    }

    private var examChart: some View {
        let exams = Array(progress.exams.suffix(15).enumerated())
        return VStack(alignment: .leading, spacing: 12) {
            Text("Помилки на іспитах").font(.headline)
            Chart {
                ForEach(exams, id: \.offset) { index, exam in
                    BarMark(x: .value("Спроба", index + 1), y: .value("Помилки", exam.mistakes))
                        .foregroundStyle(exam.passed ? Palette.green : Palette.red)
                        .cornerRadius(4)
                }
                RuleMark(y: .value("Межа", ExamRules.maxMistakes))
                    .foregroundStyle(.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            .chartXAxis(.hidden)
            .frame(height: 160)
        }
        .card()
    }

    private var themeList: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Теми: спершу найслабші").font(.headline)
            ForEach(themes) { row in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .top) {
                        Text(row.section.name).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Text(row.accuracy.map { "\(Int(($0 * 100).rounded()))%" } ?? "—")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(color(row.accuracy))
                    }
                    ProgressBar(value: Double(row.learned) / Double(max(1, row.total)), color: color(row.accuracy), height: 6)
                }
            }
        }
        .card()
    }

    private func color(_ accuracy: Double?) -> Color {
        guard let accuracy else { return .secondary }
        return accuracy >= 0.85 ? Palette.green : accuracy >= 0.6 ? Palette.orange : Palette.red
    }
}
