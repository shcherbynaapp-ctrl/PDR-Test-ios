import SwiftUI

struct OnboardingView: View {
    @Environment(AppState.self) private var app
    @State private var page = 0
    @State private var category: LicenseCategory = .b
    @State private var when: ExamWhen?

    enum ExamWhen: String, CaseIterable, Identifiable {
        case week, month, later, unknown
        var id: String { rawValue }
        var title: String {
            switch self {
            case .week: return "Протягом тижня"
            case .month: return "Протягом місяця"
            case .later: return "Пізніше"
            case .unknown: return "Ще не знаю"
            }
        }
        var days: Int? {
            switch self {
            case .week: return 7
            case .month: return 30
            default: return nil
            }
        }
    }

    private let pages = 4

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach(0..<pages, id: \.self) { i in
                    Capsule()
                        .fill(i <= page ? Palette.brand : Palette.brand.opacity(0.18))
                        .frame(height: 5)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .animation(.spring, value: page)

            TabView(selection: $page) {
                welcome.tag(0)
                features.tag(1)
                categoryPage.tag(2)
                examPage.tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut, value: page)

            Button(page == pages - 1 ? "Почати підготовку" : "Далі") { next() }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
            Text("Застосунок незалежний і не пов'язаний з МВС України.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
        }
        .background(Palette.background)
        .onAppear {
            category = app.category
            AppAnalytics.log("onboarding_start")
        }
    }

    private func next() {
        Haptics.tap()
        if page < pages - 1 {
            withAnimation { page += 1 }
            return
        }
        app.category = category
        if let days = when?.days {
            app.examDate = Calendar.current.date(byAdding: .day, value: days, to: .now)
        }
        AppAnalytics.log("onboarding_complete", ["category": category.rawValue, "exam": when?.rawValue ?? "none"])
        withAnimation(.easeInOut(duration: 0.4)) { app.onboarded = true }
    }

    // MARK: Pages

    private var welcome: some View {
        OnboardingPage {
            ZStack {
                Circle().fill(Palette.brand.opacity(0.12)).frame(width: 220, height: 220)
                Circle().fill(Palette.brand.opacity(0.18)).frame(width: 160, height: 160)
                Image(systemName: "car.fill")
                    .font(.system(size: 72, weight: .semibold))
                    .foregroundStyle(Palette.brand)
                    .symbolEffect(.bounce, value: page == 0)
                Text("2026")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(Palette.brandDeep)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Palette.yellow, in: Capsule())
                    .offset(x: 70, y: -80)
            }
        } title: {
            "Складіть теорію з першого разу"
        } text: {
            "Актуальні питання бази ГСЦ МВС з ілюстраціями та правильними відповідями. Працює без інтернету."
        }
    }

    private var features: some View {
        OnboardingPage {
            VStack(spacing: 12) {
                featureRow("stopwatch.fill", "Іспит як у сервісному центрі", "20 питань, 20 хвилин, до 2 помилок", Palette.brand)
                featureRow("list.bullet.rectangle.fill", "Навчання за темами", "Від загальних положень до домедичної допомоги", Palette.green)
                featureRow("exclamationmark.bubble.fill", "Робота над помилками", "Помилки повертаються, доки не запам'ятаєте", Palette.red)
                featureRow("book.closed.fill", "ПДР і дорожні знаки", "Повний текст Правил і всі знаки з описами", Palette.orange)
            }
            .padding(.horizontal, 4)
        } title: {
            "Усе для підготовки в одному місці"
        } text: {
            ""
        }
    }

    private func featureRow(_ symbol: String, _ title: String, _ text: String, _ color: Color) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(color)
                .frame(width: 46, height: 46)
                .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).fixedSize(horizontal: false, vertical: true)
                Text(text).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .card(padding: 12)
    }

    private var categoryPage: some View {
        OnboardingPage {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(LicenseCategory.allCases) { c in
                    Button {
                        Haptics.tap()
                        withAnimation(.spring(response: 0.3)) { category = c }
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: c.symbol).font(.title2)
                            Text(c.label).font(.headline).lineLimit(1).minimumScaleFactor(0.6)
                            Text(c.subtitle).font(.caption).foregroundStyle(.secondary)
                                .lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
                        }
                        .foregroundStyle(category == c ? Palette.brand : .primary)
                        .padding(12)
                        .frame(maxWidth: .infinity, minHeight: 104)
                        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(category == c ? Palette.brand : .clear, lineWidth: 2))
                    }
                    .buttonStyle(PressableStyle())
                }
            }
        } title: {
            "Яку категорію складаєте?"
        } text: {
            "Від категорії залежать додаткові питання в білеті. Змінити можна будь-коли."
        }
    }

    private var examPage: some View {
        OnboardingPage {
            VStack(spacing: 10) {
                ForEach(ExamWhen.allCases) { option in
                    Button {
                        Haptics.tap()
                        withAnimation(.spring(response: 0.3)) { when = option }
                    } label: {
                        HStack {
                            Text(option.title).font(.headline).foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: when == option ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(when == option ? Palette.brand : .secondary)
                        }
                        .padding(16)
                        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(when == option ? Palette.brand : .clear, lineWidth: 2))
                    }
                    .buttonStyle(PressableStyle())
                }
            }
        } title: {
            "Коли іспит?"
        } text: {
            "Покажемо, скільки днів лишилося, і допоможемо розподілити підготовку."
        }
    }
}

/// Picture on top, then a title and a text; scrolls on small screens.
struct OnboardingPage<Content: View>: View {
    @ViewBuilder let content: Content
    let title: String
    let text: String

    init(@ViewBuilder content: () -> Content, title: () -> String, text: () -> String) {
        self.content = content()
        self.title = title()
        self.text = text()
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                content
                    .padding(.top, 24)
                Text(title)
                    .font(.title.weight(.bold))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                if !text.isEmpty {
                    Text(text)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
    }
}
