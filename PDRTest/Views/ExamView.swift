import SwiftUI

/// Practice exam in the service centre format: 20 questions, 20 minutes,
/// the exam stops at the 3rd mistake.
struct ExamView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(ProgressStore.self) private var progress

    @State private var questions: [Question] = []
    @State private var answers: [Int?] = []
    @State private var current = 0
    @State private var startedAt = Date()
    @State private var now = Date()
    @State private var result: ExamRecord?
    @State private var confirmExit = false
    @State private var advancing = false

    private var mistakes: Int {
        zip(questions, answers).filter { q, a in a != nil && a != q.correctIndex }.count
    }

    private var remaining: TimeInterval {
        max(0, ExamRules.duration - now.timeIntervalSince(startedAt))
    }

    var body: some View {
        Group {
            if let result {
                ExamResultView(record: result) { app.examRunning = false }
            } else if questions.isEmpty {
                ProgressView()
            } else {
                examBody
            }
        }
        .background(Palette.background)
        .onAppear(perform: start)
        .task(id: result == nil) {
            while result == nil && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                now = Date()
                if !questions.isEmpty && remaining <= 0 && result == nil { finish(.timeUp) }
            }
        }
    }

    private func start() {
        guard questions.isEmpty else { return }
        if ScreenshotMode.isOn {
            var rng = SeededGenerator(seed: 3)
            questions = ExamBuilder.make(category: app.category, using: &rng)
            answers = Array(repeating: nil, count: questions.count)
            for i in 0..<6 { answers[i] = questions[i].correctIndex }
            current = 6
            startedAt = Date().addingTimeInterval(-247)
            if ScreenshotMode.scene == "result" {
                for i in questions.indices { answers[i] = questions[i].correctIndex }
                answers[11] = (questions[11].correctIndex + 1) % questions[11].options.count
                startedAt = Date().addingTimeInterval(-761)
                DispatchQueue.main.async { finish(.finished) }
            }
        } else {
            questions = ExamBuilder.make(category: app.category)
            answers = Array(repeating: nil, count: questions.count)
            startedAt = Date()
        }
        now = Date()
        AppAnalytics.log("exam_start", ["category": app.category.rawValue, "premium": store.isPremium ? 1 : 0])
    }

    private var examBody: some View {
        VStack(spacing: 0) {
            header
            numberStrip
            ScrollView {
                QuestionContent(question: questions[current], selected: answers[current], reveal: true) { pick($0) }
                    .padding()
                    .padding(.bottom, 90)
                    .id(questions[current].id)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .move(edge: .leading).combined(with: .opacity)))
            }
            .overlay(alignment: .bottom) { bottomBar }
        }
        .confirmationDialog("Завершити іспит?", isPresented: $confirmExit, titleVisibility: .visible) {
            Button("Завершити і подивитися результат", role: .destructive) { finish(.abandoned) }
            Button("Продовжити іспит", role: .cancel) {}
        } message: {
            Text("Питання без відповіді зарахуються як невирішені.")
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button { confirmExit = true } label: {
                Image(systemName: "xmark").font(.headline).frame(width: 40, height: 40)
            }
            .accessibilityLabel("Завершити іспит")
            Spacer()
            Label(timeText, systemImage: "timer")
                .font(.headline.monospacedDigit())
                .foregroundStyle(remaining < 120 ? Palette.red : .primary)
                .contentTransition(.numericText())
            Spacer()
            HStack(spacing: 4) {
                Image(systemName: "xmark.circle.fill")
                Text("\(mistakes) з \(ExamRules.maxMistakes)")
            }
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(mistakes == 0 ? Color.secondary : Palette.red)
        }
        .padding(.horizontal)
        .padding(.top, 6)
    }

    private var timeText: String {
        let s = Int(remaining.rounded(.up))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    private var numberStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(questions.indices, id: \.self) { i in
                        Button {
                            withAnimation(.easeInOut(duration: 0.25)) { current = i }
                        } label: {
                            Text("\(i + 1)")
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .frame(width: 38, height: 38)
                                .foregroundStyle(cellText(i))
                                .background(cellColor(i), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(i == current ? Palette.brand : .clear, lineWidth: 2))
                        }
                        .id(i)
                        .accessibilityLabel("Питання \(i + 1)")
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 10)
            }
            .onChange(of: current) { _, value in withAnimation { proxy.scrollTo(value, anchor: .center) } }
        }
    }

    private func cellColor(_ i: Int) -> Color {
        guard let a = answers[i] else { return Palette.card }
        return a == questions[i].correctIndex ? Palette.green : Palette.red
    }

    private func cellText(_ i: Int) -> Color { answers[i] == nil ? .primary : .white }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if answers[current] == nil {
                Button("Пропустити") { goToNextOpen() }
                    .buttonStyle(SecondaryButtonStyle())
            } else if answers.contains(where: { $0 == nil }) {
                Button("Наступне питання") { goToNextOpen() }
                    .buttonStyle(PrimaryButtonStyle())
            } else {
                Button("Завершити іспит") { finish(.finished) }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .padding(.horizontal)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(.bar)
    }

    private func pick(_ option: Int) {
        guard answers[current] == nil, result == nil else { return }
        let q = questions[current]
        let correct = option == q.correctIndex
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { answers[current] = option }
        progress.record(q, correct: correct)
        correct ? Haptics.success() : Haptics.error()
        if mistakes > ExamRules.maxMistakes {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { finish(.tooManyMistakes) }
            return
        }
        if !answers.contains(where: { $0 == nil }) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { finish(.finished) }
            return
        }
        advancing = true
        let answered = current
        DispatchQueue.main.asyncAfter(deadline: .now() + (correct ? 0.7 : 1.4)) {
            guard advancing, current == answered else { return }
            advancing = false
            goToNextOpen()
        }
    }

    private func goToNextOpen() {
        advancing = false
        let order = Array(current + 1 ..< questions.count) + Array(0 ..< current)
        if let next = order.first(where: { answers[$0] == nil }) {
            withAnimation(.easeInOut(duration: 0.3)) { current = next }
        }
    }

    private func finish(_ ending: ExamRecord.Ending) {
        guard result == nil else { return }
        let record = ExamRecord(date: startedAt, category: app.category, questionIds: questions.map(\.id),
                                answers: answers, duration: min(ExamRules.duration, Date().timeIntervalSince(startedAt)),
                                ending: ending)
        if !ScreenshotMode.isOn { progress.add(record) }
        AppAnalytics.log("exam_finish", ["passed": record.passed ? 1 : 0, "mistakes": record.mistakes,
                                         "ending": ending.rawValue])
        record.passed ? Haptics.success() : Haptics.error()
        withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { result = record }
    }
}
