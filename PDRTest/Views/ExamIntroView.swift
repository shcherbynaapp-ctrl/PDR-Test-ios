import SwiftUI

struct ExamIntroView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(ProgressStore.self) private var progress
    @AppStorage(PrefKeys.centreStyle) private var centreStyle = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 10) {
                    Image(systemName: "stopwatch.fill")
                        .font(.system(size: 52, weight: .semibold))
                        .foregroundStyle(Palette.brand)
                        .symbolEffect(.pulse)
                    Text("Пробний іспит")
                        .font(.largeTitle.weight(.bold))
                    Text("Категорія \(app.category.label)")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 10)

                VStack(alignment: .leading, spacing: 14) {
                    rule("list.number", "20 питань з бази ГСЦ: ПДР, безпечне водіння, питання категорії, домедична допомога")
                    rule("timer", "20 хвилин на весь іспит")
                    rule("xmark.circle", "Не більше 2 помилок. Після третьої іспит закінчується, як у сервісному центрі")
                    rule("arrow.uturn.forward", "Можна пропускати питання й повертатися до них за номером")
                }
                .card()

                centreStyleCard

                if !store.isPremium {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "info.circle.fill").foregroundStyle(Palette.brand)
                        Text(ExamAllowance.started < Access.freeExams
                             ? "У безкоштовній версії доступна одна спроба іспиту. З Преміум — без обмежень."
                             : "Безкоштовну спробу використано. Безліміт іспитів — у Преміум.")
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .card()
                }

                Button(ExamAllowance.canStart(premium: store.isPremium) ? "Почати іспит" : "Відкрити безліміт іспитів") {
                    start()
                }
                .buttonStyle(PrimaryButtonStyle())

                if !progress.exams.isEmpty { history }
            }
            .padding()
        }
        .background(Palette.background)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var centreStyleCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            if store.isPremium {
                Toggle(isOn: $centreStyle) {
                    Label("Режим сервісного центру", systemImage: "desktopcomputer")
                }
            } else {
                Button { app.showPaywall(.lockedFeature) } label: {
                    HStack {
                        Label("Режим сервісного центру", systemImage: "desktopcomputer").foregroundStyle(.primary)
                        Spacer()
                        PremiumBadge()
                    }
                }
            }
            Text("Екран як на іспиті: усі 20 номерів, вибір відповіді з підтвердженням і без підказки, чи правильно. Результат — наприкінці.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private func rule(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).foregroundStyle(Palette.brand).frame(width: 24)
            Text(text).font(.body).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func start() {
        if ExamAllowance.canStart(premium: store.isPremium) {
            if !store.isPremium { ExamAllowance.registerStart() }
            app.examRunning = true
        } else {
            app.showPaywall(.secondExam)
        }
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ваші спроби").font(.headline)
            ForEach(progress.exams.suffix(10).reversed()) { exam in
                HStack {
                    Image(systemName: exam.passed ? "checkmark.seal.fill" : "xmark.octagon.fill")
                        .foregroundStyle(exam.passed ? Palette.green : Palette.red)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exam.passed ? "Складено" : "Не складено").font(.subheadline.weight(.semibold))
                        Text(exam.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(exam.correct)/\(exam.questionIds.count)")
                        .font(.subheadline.weight(.bold).monospacedDigit())
                }
            }
        }
        .card()
    }
}
