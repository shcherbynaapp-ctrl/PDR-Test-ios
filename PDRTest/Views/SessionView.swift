import SwiftUI

/// Practice session: one question after another with the answer shown at once.
struct SessionView: View {
    let request: SessionRequest

    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(ProgressStore.self) private var progress
    @Environment(\.dismiss) private var dismiss

    @State private var index = 0
    @State private var selected: Int?
    @State private var right = 0
    @State private var wrong = 0
    @State private var wrongIds: [String] = []
    @State private var finished = false
    @State private var showPaywall: PaywallRequest?
    @State private var showReview = false
    @State private var shownAt = Date()
    @AppStorage(PrefKeys.instantAnswers) private var instant = true

    /// Set when the learner repeats the mistakes of this session in place.
    @State private var retryIds: [String]?
    /// The wrong option picked for each missed question.
    @State private var wrongPicks: [String: Int] = [:]

    private var kind: SessionKind { retryIds == nil ? request.kind : .custom("retry") }
    private var title: String { retryIds == nil ? request.title : "Робота над помилками" }

    private var questions: [Question] {
        (retryIds ?? request.questionIds).compactMap { DataStore.shared.questionsById[$0] }
    }

    var body: some View {
        NavigationStack {
            Group {
                if finished || questions.isEmpty {
                    summary
                } else {
                    questionPage
                }
            }
            .background(Palette.background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { close() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Закрити")
                }
                if !finished && !questions.isEmpty && instant {
                    ToolbarItem(placement: .topBarTrailing) {
                        HStack(spacing: 10) {
                            Label("\(right)", systemImage: "checkmark.circle.fill").foregroundStyle(Palette.green)
                            Label("\(wrong)", systemImage: "xmark.circle.fill").foregroundStyle(Palette.red)
                        }
                        .labelStyle(.titleAndIcon)
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                    }
                }
            }
        }
        .onAppear {
            index = min(request.startIndex, max(0, questions.count - 1))
            if ScreenshotMode.scene == "question" || ScreenshotMode.scene == "daily", questions.indices.contains(index) {
                let q = questions[index]
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { answer(q.correctIndex, for: q) }
            }
            AppAnalytics.log("session_start", ["kind": kindName, "count": questions.count])
        }
        .sheet(item: $showPaywall) { PaywallView(request: $0) }
        .sheet(isPresented: $showReview) { ReviewPromptView() }
    }

    // MARK: Question page

    private var questionPage: some View {
        let question = questions[index]
        return VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack {
                    Text("Питання \(index + 1) з \(questions.count)")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                    Spacer()
                    if let stat = progress.stat(question.id), stat.right + stat.wrong > 0 {
                        Text(stat.lastAnswerCorrect ? "Минулого разу: правильно" : "Минулого разу: помилка")
                            .font(.caption)
                            .foregroundStyle(stat.lastAnswerCorrect ? Palette.green : Palette.red)
                    }
                }
                ProgressBar(value: Double(index + (selected == nil ? 0 : 1)) / Double(questions.count))
            }
            .padding(.horizontal)
            .padding(.vertical, 10)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        QuestionContent(question: question, selected: selected, reveal: instant) { answer($0, for: question) }
                            .id("top")
                        if selected != nil && instant {
                            explanation(for: question)
                                .id("explanation")
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    }
                    .padding()
                    .padding(.bottom, 90)
                }
                .onChange(of: index) { _, _ in
                    proxy.scrollTo("top", anchor: .top)
                    shownAt = Date()
                }
                .onChange(of: selected) { _, value in
                    if value != nil && instant {
                        withAnimation(.easeInOut(duration: 0.4).delay(0.25)) { proxy.scrollTo("explanation", anchor: .bottom) }
                    }
                }
            }
        }
        .overlay(alignment: .bottom) { bottomBar }
        .id(question.id)
        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)))
    }

    @ViewBuilder
    private func explanation(for question: Question) -> some View {
        if store.isPremium {
            ExplanationCard(question: question)
        } else {
            LockedCard(title: "Пояснення з пунктом ПДР",
                       text: "Дізнайтеся, який пункт Правил стоїть за правильною відповіддю.") {
                showPaywall = PaywallRequest(source: .explanation)
            }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if selected == nil {
                Button("Пропустити") { next() }
                    .buttonStyle(SecondaryButtonStyle())
            } else {
                Button(index + 1 < questions.count ? "Далі" : "Завершити") { next() }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .padding(.horizontal)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(.bar)
    }

    private func answer(_ option: Int, for question: Question) {
        guard selected == nil else { return }
        let correct = option == question.correctIndex
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { selected = option }
        progress.record(question, correct: correct, seconds: Date().timeIntervalSince(shownAt))
        if correct {
            right += 1
        } else {
            wrong += 1
            wrongIds.append(question.id)
            wrongPicks[question.id] = option
        }
        if instant {
            correct ? Haptics.success() : Haptics.error()
        } else {
            // Exam-like mode: no hint which answer is right, move on by itself.
            Haptics.tap()
            let answered = index
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                if index == answered && selected != nil && !finished { next() }
            }
        }
    }

    private func next() {
        if index + 1 < questions.count {
            withAnimation(.easeInOut(duration: 0.3)) {
                index += 1
                selected = nil
            }
            if kind == .marathon {
                progress.marathonPosition = index
                progress.saveMarathon()
            }
        } else {
            if kind == .marathon {
                progress.marathonOrder = []
                progress.marathonPosition = 0
                progress.saveMarathon()
            }
            if kind == .daily { progress.recordDaily(score: right) }
            withAnimation(.spring) { finished = true }
            AppAnalytics.log("session_finish", ["kind": kindName, "right": right, "wrong": wrong])
            let total = right + wrong
            if total >= 10, Double(right) / Double(total) >= 0.8, ReviewPolicy.shouldAsk {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { showReview = true }
            }
        }
    }

    private func close() {
        if kind == .marathon {
            progress.marathonPosition = index + (selected == nil ? 0 : 1)
            progress.saveMarathon()
        }
        dismiss()
    }

    private var kindName: String {
        switch kind {
        case .theme: return "theme"
        case .mistakes: return "mistakes"
        case .review: return "review"
        case .marathon: return "marathon"
        case .hard: return "hard"
        case .daily: return "daily"
        case .custom: return "custom"
        }
    }

    // MARK: Summary

    private var lockedInTheme: Int {
        guard case .theme(let sectionId) = kind, !store.isPremium else { return 0 }
        let all = DataStore.shared.questionsBySection[sectionId]?.count ?? 0
        return all - Access.openQuestions(in: sectionId, premium: false).count
    }

    private var summary: some View {
        ScrollView {
            VStack(spacing: 20) {
                if questions.isEmpty {
                    EmptyStateView(symbol: "checkmark.circle", title: "Тут поки порожньо",
                                   text: "Немає питань для цього режиму.")
                } else {
                    let total = max(1, right + wrong)
                    let ratio = Double(right) / Double(total)
                    ZStack {
                        ProgressRing(value: ratio, lineWidth: 14, color: ratio >= 0.9 ? Palette.green : Palette.orange)
                            .frame(width: 150, height: 150)
                        VStack(spacing: 2) {
                            Text("\(Int((ratio * 100).rounded()))%").font(.largeTitle.weight(.bold).monospacedDigit())
                            Text("правильно").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.top, 24)
                    Text(ratio >= 0.9 ? "Чудовий результат!" : ratio >= 0.7 ? "Добре, ще трохи практики" : "Варто повторити")
                        .font(.title2.weight(.bold))
                        .multilineTextAlignment(.center)
                    HStack {
                        StatPill(value: "\(right)", label: "правильно", color: Palette.green)
                        StatPill(value: "\(wrong)", label: Plural.mistakes(wrong), color: Palette.red)
                        StatPill(value: "\(questions.count - right - wrong)", label: "пропущено")
                    }
                    .card()
                }

                if !wrongIds.isEmpty { reviewList }

                if lockedInTheme > 0 {
                    LockedCard(title: "Ще \(lockedInTheme) \(Plural.questions(lockedInTheme)) цієї теми",
                               text: "Відкрийте всі питання бази ГСЦ з Преміум.") {
                        showPaywall = PaywallRequest(source: .lockedTheme)
                    }
                }

                VStack(spacing: 12) {
                    if !wrongIds.isEmpty {
                        Button("Повторити помилки (\(wrongIds.count))") { restart(with: wrongIds) }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                    Button("Готово") { dismiss() }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
            .padding()
        }
    }

    /// Wrong answers with the right ones (most useful in the exam-like mode).
    private var reviewList: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Розбір помилок").font(.headline)
            ForEach(wrongIds, id: \.self) { id in
                if let q = DataStore.shared.questionsById[id] {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(q.text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        if let pick = wrongPicks[id], q.options.indices.contains(pick) {
                            Label(q.options[pick], systemImage: "xmark.circle.fill")
                                .font(.subheadline)
                                .foregroundStyle(Palette.red)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Label(q.options[q.correctIndex], systemImage: "checkmark.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.green)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .card()
    }

    /// Starts over with the given questions in the same screen.
    private func restart(with ids: [String]) {
        withAnimation(.easeInOut(duration: 0.3)) {
            retryIds = ids.shuffled()
            index = 0
            selected = nil
            right = 0
            wrong = 0
            wrongIds = []
            wrongPicks = [:]
            finished = false
        }
        shownAt = Date()
        AppAnalytics.log("session_start", ["kind": "retry", "count": ids.count])
    }
}
