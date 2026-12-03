import SwiftUI
import UIKit

/// Progress report for an instructor, as a PDF (Premium).
@MainActor
enum ReportPDF {
    static func make(progress: ProgressStore, category: LicenseCategory, examDate: Date?) -> URL? {
        let view = ReportView(data: ReportData(progress: progress, category: category, examDate: examDate))
            .frame(width: 595)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(width: 595, height: nil)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ПДР-Тест-звіт.pdf")
        try? FileManager.default.removeItem(at: url)
        var ok = false
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            ctx.beginPDFPage(nil)
            draw(ctx)
            ctx.endPDFPage()
            ctx.closePDF()
            ok = true
        }
        return ok ? url : nil
    }
}

struct ReportData {
    struct ThemeLine: Identifiable {
        let name: String
        let accuracy: Double?
        let learned: Int
        let total: Int
        var id: String { name }
    }

    let category: LicenseCategory
    let examDate: Date?
    let chance: Double
    let learned: Int
    let total: Int
    let accuracy: Double?
    let answers: Int
    let streak: Int
    let exams: [ExamRecord]
    let themes: [ThemeLine]

    @MainActor
    init(progress: ProgressStore, category: LicenseCategory, examDate: Date?) {
        let pool = DataStore.shared.questions(for: category)
        self.category = category
        self.examDate = examDate
        chance = Readiness.passChance(progress: progress, category: category)
        learned = progress.learnedCount(in: pool)
        total = pool.count
        accuracy = progress.accuracy(in: pool)
        answers = progress.totalAnswers
        streak = progress.streakDays
        exams = Array(progress.exams.suffix(12).reversed())
        themes = DataStore.shared.sections(for: category).map { section in
            let qs = DataStore.shared.questionsBySection[section.id] ?? []
            return ThemeLine(name: section.name, accuracy: progress.accuracy(in: qs),
                             learned: progress.learnedCount(in: qs), total: qs.count)
        }
    }
}

struct ReportView: View {
    let data: ReportData

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Звіт про підготовку до теоретичного іспиту").font(.system(size: 18, weight: .bold))
                    Text("ПДР Тест · категорія \(data.category.label) · \(Date.now.formatted(date: .long, time: .omitted))")
                        .font(.system(size: 11)).foregroundStyle(.gray)
                    if let date = data.examDate {
                        Text("Дата іспиту: \(date.formatted(date: .long, time: .omitted))").font(.system(size: 11)).foregroundStyle(.gray)
                    }
                }
                Spacer()
                Text("\(Int((data.chance * 100).rounded()))%")
                    .font(.system(size: 30, weight: .heavy))
                    .foregroundStyle(Palette.brand)
            }
            HStack(spacing: 10) {
                cell("Шанс скласти", "\(Int((data.chance * 100).rounded()))%")
                cell("Вивчено", "\(data.learned) з \(data.total)")
                cell("Точність", data.accuracy.map { "\(Int(($0 * 100).rounded()))%" } ?? "—")
                cell("Відповідей", "\(data.answers)")
                cell("Днів поспіль", "\(data.streak)")
            }
            if !data.exams.isEmpty {
                Text("Пробні іспити").font(.system(size: 14, weight: .bold))
                VStack(spacing: 0) {
                    ForEach(data.exams) { exam in
                        HStack {
                            Text(exam.date.formatted(date: .abbreviated, time: .shortened)).frame(width: 150, alignment: .leading)
                            Text("\(exam.correct) з \(exam.questionIds.count)").frame(width: 70, alignment: .leading)
                            Text("\(exam.mistakes) \(Plural.mistakes(exam.mistakes))").frame(width: 90, alignment: .leading)
                            Text(exam.passed ? "складено" : "не складено")
                                .foregroundStyle(exam.passed ? Palette.green : Palette.red)
                            Spacer()
                        }
                        .font(.system(size: 10))
                        .padding(.vertical, 3)
                        Divider()
                    }
                }
            }
            Text("Теми").font(.system(size: 14, weight: .bold))
            VStack(spacing: 0) {
                ForEach(data.themes) { theme in
                    HStack(alignment: .top) {
                        Text(theme.name).frame(maxWidth: .infinity, alignment: .leading)
                        Text("\(theme.learned)/\(theme.total)").frame(width: 60, alignment: .trailing)
                        Text(theme.accuracy.map { "\(Int(($0 * 100).rounded()))%" } ?? "—")
                            .frame(width: 44, alignment: .trailing)
                            .foregroundStyle(color(theme.accuracy))
                    }
                    .font(.system(size: 9))
                    .padding(.vertical, 2)
                    Divider()
                }
            }
            Text("Звіт сформовано застосунком ПДР Тест за відповідями учня. Застосунок незалежний і не є офіційним продуктом МВС.")
                .font(.system(size: 8)).foregroundStyle(.gray)
        }
        .foregroundStyle(.black)
        .padding(32)
        .background(Color.white)
    }

    private func cell(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 14, weight: .bold))
            Text(title).font(.system(size: 9)).foregroundStyle(.gray)
        }
        .frame(maxWidth: .infinity)
        .padding(8)
        .background(Color(white: 0.95), in: RoundedRectangle(cornerRadius: 8))
    }

    private func color(_ accuracy: Double?) -> Color {
        guard let accuracy else { return .gray }
        return accuracy >= 0.85 ? Palette.green : accuracy >= 0.6 ? Palette.orange : Palette.red
    }
}

// MARK: - Share a result picture

struct ResultShareCard: View {
    let record: ExamRecord

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Text("ПДР Тест").font(.system(size: 22, weight: .heavy))
                Spacer()
                Text("2026").font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(Color(hex: 0x0A2578))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Color(hex: 0xFFC93C), in: Capsule())
            }
            Image(systemName: record.passed ? "checkmark.seal.fill" : "flag.checkered")
                .font(.system(size: 84, weight: .bold))
                .foregroundStyle(record.passed ? Color(hex: 0x34D17A) : Color(hex: 0xFFC93C))
            Text(record.passed ? "Пробний іспит складено!" : "Тренуюся до іспиту")
                .font(.system(size: 30, weight: .bold))
                .multilineTextAlignment(.center)
            Text("\(record.correct) з \(record.questionIds.count) правильно · \(Int(record.duration) / 60) хв")
                .font(.system(size: 20, weight: .semibold))
                .opacity(0.9)
            Text("Теоретичний іспит на посвідчення водія: 20 питань, 20 хвилин")
                .font(.system(size: 15))
                .multilineTextAlignment(.center)
                .opacity(0.75)
        }
        .foregroundStyle(.white)
        .padding(36)
        .frame(width: 540, height: 540)
        .background(LinearGradient(colors: [Color(hex: 0x2F6BFF), Color(hex: 0x1238A8)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
    }

    @MainActor
    static func image(for record: ExamRecord) -> UIImage? {
        let renderer = ImageRenderer(content: ResultShareCard(record: record))
        renderer.scale = 2
        return renderer.uiImage
    }
}
