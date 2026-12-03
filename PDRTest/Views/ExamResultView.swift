import SwiftUI

/// Exam result: passed or not, mistakes with right answers, weak themes.
/// The free version shows the paywall here after the first exam.
struct ExamResultView: View {
    let record: ExamRecord
    let onClose: () -> Void

    @Environment(Store.self) private var store
    @Environment(ProgressStore.self) private var progress
    @State private var appeared = false
    @State private var paywall: PaywallRequest?
    @State private var review: Question?
    @State private var showReviewPrompt = false
    @State private var shareImage: UIImage?

    private var questions: [Question] { record.questionIds.compactMap { DataStore.shared.questionsById[$0] } }

    private struct Missed: Identifiable {
        let question: Question
        let answer: Int?
        var id: String { question.id }
    }

    private struct WeakTheme: Identifiable {
        let section: ExamSection
        let count: Int
        var id: String { section.id }
    }

    /// Questions answered wrong or left without an answer.
    private var missed: [Missed] {
        zip(questions, record.answers).filter { q, a in a != q.correctIndex }.map { Missed(question: $0, answer: $1) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    hero
                    stats
                    if !weakThemes.isEmpty { weak }
                    if !missed.isEmpty { mistakesList }
                    if !store.isPremium {
                        LockedCard(title: "Безліміт іспитів і всі питання",
                                   text: "Тренуйтеся до впевненого результату з Преміум.") {
                            paywall = PaywallRequest(source: .afterFirstExam, exam: record)
                        }
                    }
                    if let shareImage {
                        ShareLink(item: Image(uiImage: shareImage),
                                  preview: SharePreview("Мій результат пробного іспиту", image: Image(uiImage: shareImage))) {
                            Label("Поділитися результатом", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }
                    Button("Готово", action: onClose).buttonStyle(PrimaryButtonStyle())
                }
                .padding()
            }
            .background(Palette.background)
            .navigationTitle("Результат іспиту")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: onClose) { Image(systemName: "xmark") }.accessibilityLabel("Закрити")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if let shareImage {
                        ShareLink(item: Image(uiImage: shareImage),
                                  preview: SharePreview("Мій результат пробного іспиту", image: Image(uiImage: shareImage))) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .accessibilityLabel("Поділитися результатом")
                    }
                }
            }
        }
        .sheet(item: $paywall) { PaywallView(request: $0) }
        .sheet(item: $review) { q in
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        QuestionContent(question: q, selected: answer(for: q) ?? q.correctIndex, reveal: true) { _ in }
                        if store.isPremium { ExplanationCard(question: q) }
                    }
                    .padding()
                }
                .background(Palette.background)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { review = nil } } }
            }
        }
        .sheet(isPresented: $showReviewPrompt) { ReviewPromptView() }
        .onAppear {
            shareImage = ResultShareCard.image(for: record)
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7).delay(0.15)) { appeared = true }
            if !store.isPremium && !ScreenshotMode.isOn {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                    paywall = PaywallRequest(source: .afterFirstExam, exam: record)
                }
            } else if record.passed && ReviewPolicy.shouldAsk {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { showReviewPrompt = true }
            }
        }
    }

    private func answer(for q: Question) -> Int? {
        guard let i = record.questionIds.firstIndex(of: q.id) else { return nil }
        return record.answers[i]
    }

    private var hero: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill((record.passed ? Palette.green : Palette.red).opacity(0.14))
                    .frame(width: 130, height: 130)
                    .scaleEffect(appeared ? 1 : 0.4)
                Image(systemName: record.passed ? "checkmark.seal.fill" : "xmark.octagon.fill")
                    .font(.system(size: 64, weight: .bold))
                    .foregroundStyle(record.passed ? Palette.green : Palette.red)
                    .scaleEffect(appeared ? 1 : 0.2)
                    .symbolEffect(.bounce, value: appeared)
            }
            Text(record.passed ? "Іспит складено!" : "Іспит не складено")
                .font(.largeTitle.weight(.bold))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
            Text(reason)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 12)
        .opacity(appeared ? 1 : 0)
    }

    private var reason: String {
        switch record.ending {
        case .finished where record.passed:
            return "У сервісному центрі такий результат був би зарахований."
        case .finished:
            return "Допускається не більше \(ExamRules.maxMistakes) помилок."
        case .tooManyMistakes:
            return "Третя помилка — у сервісному центрі іспит на цьому закінчується."
        case .timeUp:
            return "Час вийшов: на іспит дається 20 хвилин."
        case .abandoned:
            return "Іспит завершено достроково."
        }
    }

    private var stats: some View {
        HStack {
            StatPill(value: "\(record.correct)/\(record.questionIds.count)", label: "правильно", color: Palette.green)
            StatPill(value: "\(record.mistakes)", label: Plural.mistakes(record.mistakes), color: Palette.red)
            StatPill(value: durationText, label: "час")
        }
        .card()
    }

    private var durationText: String {
        let s = Int(record.duration)
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    /// Themes of the questions answered wrong, most mistakes first.
    private var weakThemes: [WeakTheme] {
        var counts: [String: Int] = [:]
        for m in missed where m.answer != nil { counts[m.question.sectionId, default: 0] += 1 }
        return counts.compactMap { id, n in DataStore.shared.sectionsById[id].map { WeakTheme(section: $0, count: n) } }
            .sorted { $0.count > $1.count }
    }

    private var weak: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Слабкі теми").font(.headline)
            ForEach(weakThemes) { theme in
                HStack(alignment: .top) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Palette.orange)
                    Text(theme.section.name).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Text("\(theme.count)").font(.subheadline.weight(.bold)).foregroundStyle(Palette.red)
                }
            }
        }
        .card()
    }

    private var mistakesList: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Розбір помилок").font(.headline)
            ForEach(missed) { item in
                let q = item.question
                let a = item.answer
                Button { review = q } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: a == nil ? "questionmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(a == nil ? Color.secondary : Palette.red)
                        Text(q.text)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(PressableStyle())
            }
        }
        .card()
    }
}
