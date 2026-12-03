import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(ProgressStore.self) private var progress
    @State private var showCategory = false
    @State private var path: [HomeRoute] = []

    private var pool: [Question] { DataStore.shared.questions(for: app.category) }
    private var openPool: [Question] { pool.filter { Access.isOpen($0, premium: store.isPremium) } }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 16) {
                    topBar
                    planCard
                    dailyCard
                    readinessCard
                    examCard
                    sectionTitle("Навчання")
                    tiles
                    sectionTitle("Тренажери")
                    trainerTiles
                    sectionTitle("Корисне")
                    extraTiles
                    disclaimer
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background { HomeBackground() }
            .navigationTitle("ПДР Тест")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink(value: HomeRoute.search) {
                        Image(systemName: "magnifyingglass")
                    }
                    .accessibilityLabel("Пошук")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if !store.isPremium {
                        Button { app.showPaywall(.home) } label: { PremiumBadge() }
                            .accessibilityLabel("Отримати Преміум")
                    }
                }
            }
            .navigationDestination(for: HomeRoute.self) { route in
                switch route {
                case .mistakes: MistakesView()
                case .review: ReviewHubView()
                case .stats: StatsView()
                case .examIntro: ExamIntroView()
                case .search: SearchView()
                case .plan: PlanView()
                case .achievements: AchievementsView()
                case .fines: FinesView()
                case .examDay: ExamDayView()
                case .practical: PracticalExamView()
                case .signsTrainer: SignsTrainerView()
                case .crossings: IntersectionsView()
                case .crossingGame(let index): CrossingGameView(startIndex: index) { _ in }
                }
            }
            .onAppear {
                guard path.isEmpty, app.session == nil else { return }
                switch ScreenshotMode.scene {
                case "crossings": path = [.crossingGame(3)]
                case "stats": path = [.stats]
                case "plan": path = [.plan]
                case "daily": DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { startDaily() }
                default: break
                }
            }
            .sheet(isPresented: $showCategory) { CategoryPickerSheet() }
        }
    }

    enum HomeRoute: Hashable {
        case mistakes, review, stats, examIntro, search, plan, achievements, fines, examDay, practical, signsTrainer, crossings
        case crossingGame(Int)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.title3.weight(.bold))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
    }

    // MARK: Plan and daily challenge

    private var planCard: some View {
        let goal = StudyPlan.dailyGoal(progress: progress, pool: openPool, daysLeft: app.daysToExam)
        let done = progress.answeredToday()
        return NavigationLink(value: HomeRoute.plan) {
            HStack(spacing: 14) {
                ZStack {
                    ProgressRing(value: Double(done) / Double(max(1, goal)), lineWidth: 7,
                                 color: done >= goal ? Palette.green : Palette.brand)
                    if let days = app.daysToExam, days >= 0 {
                        VStack(spacing: -2) {
                            Text("\(days)").font(.headline.weight(.heavy).monospacedDigit())
                            Text("дн.").font(.caption2).foregroundStyle(.secondary)
                        }
                    } else {
                        Image(systemName: "calendar").font(.title3).foregroundStyle(Palette.brand)
                    }
                }
                .frame(width: 58, height: 58)
                VStack(alignment: .leading, spacing: 4) {
                    Text(planTitle).font(.headline).foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(done >= goal ? "Норму на сьогодні виконано" : "Сьогодні: \(min(done, goal)) з \(goal) \(Plural.questions(goal))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .card()
        }
        .buttonStyle(PressableStyle())
    }

    private var planTitle: String {
        guard let days = app.daysToExam, days >= 0 else { return "Вкажіть дату іспиту" }
        if days == 0 { return "Іспит сьогодні — успіху!" }
        return "До іспиту \(days) \(Plural.days(days))"
    }

    private var dailyCard: some View {
        let done = progress.dailyScoreToday
        return Button { startDaily() } label: {
            HStack(spacing: 14) {
                Image(systemName: done == nil ? "flame.fill" : "checkmark.seal.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(done == nil ? AnyShapeStyle(Palette.premiumGradient) : AnyShapeStyle(Palette.green),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .symbolEffect(.bounce, value: done == nil)
                VStack(alignment: .leading, spacing: 4) {
                    Text(done == nil ? "Виклик дня: 10 питань" : "Виклик дня: \(done ?? 0) з \(ProgressStore.dailySize)")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(done == nil ? "Щодня 10 нових питань" : "Завтра будуть нові питання")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Text(done == nil ? "Почати" : "Ще раз")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.brand)
            }
            .card()
        }
        .buttonStyle(PressableStyle())
    }

    private func startDaily() {
        app.session = SessionRequest(kind: .daily, title: "Виклик дня",
                                     questionIds: progress.dailyQuestionIds(pool: openPool))
    }

    // MARK: Useful

    private var extraTiles: some View {
        let level = Achievements.level(progress)
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            NavigationLink(value: HomeRoute.achievements) {
                FeatureTile(title: "Досягнення", subtitle: "Рівень \(level.index + 1): \(level.title)",
                            symbol: "trophy.fill", color: Palette.yellow)
            }
            .buttonStyle(PressableStyle())
            NavigationLink(value: HomeRoute.examDay) {
                FeatureTile(title: "День іспиту", subtitle: "Документи й запис у ТСЦ",
                            symbol: "checklist", color: Palette.brand)
            }
            .buttonStyle(PressableStyle())
            NavigationLink(value: HomeRoute.fines) {
                FeatureTile(title: "Штрафи", subtitle: "Порушення й суми за КУпАП",
                            symbol: "banknote.fill", color: Palette.red)
            }
            .buttonStyle(PressableStyle())
            premiumTile(title: "Практичний іспит", subtitle: "Вправи, маршрут, помилки",
                        symbol: "steeringwheel", color: Palette.green) {
                AnyView(NavigationLink(value: HomeRoute.practical) {
                    tileLabel("Практичний іспит", "Вправи, маршрут, помилки", "steeringwheel", Palette.green)
                }
                .buttonStyle(PressableStyle()))
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button { showCategory = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: app.category.symbol)
                    Text("Категорія \(app.category.label)").lineLimit(1).minimumScaleFactor(0.7)
                    Image(systemName: "chevron.down").font(.caption.weight(.bold))
                }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Palette.card, in: Capsule())
            }
            .buttonStyle(PressableStyle())
            Spacer(minLength: 4)
            if progress.streakDays > 0 {
                Label("\(progress.streakDays) \(Plural.days(progress.streakDays))", systemImage: "flame.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.orange)
                    .lineLimit(1)
            }
        }
    }

    // MARK: Readiness

    private var readinessCard: some View {
        let chance = Readiness.passChance(progress: progress, category: app.category)
        let learned = progress.learnedCount(in: pool)
        return Button {
            if !store.isPremium { app.showPaywall(.lockedFeature) }
        } label: {
            HStack(spacing: 18) {
                ZStack {
                    ProgressRing(value: store.isPremium ? chance : 0.62, lineWidth: 11,
                                 color: chance >= 0.8 ? Palette.green : chance >= 0.5 ? Palette.orange : Palette.red)
                    if store.isPremium {
                        Text("\(Int((chance * 100).rounded()))%")
                            .font(.title2.weight(.bold).monospacedDigit())
                            .minimumScaleFactor(0.6)
                    } else {
                        Image(systemName: "lock.fill").font(.title2).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 92, height: 92)
                .blur(radius: store.isPremium ? 0 : 0.5)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Шанс скласти іспит зараз")
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Вивчено \(learned) з \(pool.count) \(Plural.questions(pool.count))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if !store.isPremium {
                        HStack(spacing: 6) {
                            PremiumBadge(small: true)
                            Text("Прогноз у Преміум").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .card()
        }
        .buttonStyle(PressableStyle())
        .disabled(store.isPremium)
    }

    // MARK: Exam

    private var examCard: some View {
        NavigationLink(value: HomeRoute.examIntro) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Іспит як у сервісному центрі")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("20 питань · 20 хвилин · до 2 помилок")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "stopwatch.fill")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(Palette.yellow)
                }
                HStack {
                    Text("Почати іспит")
                        .font(.headline)
                        .foregroundStyle(Palette.brandDeep)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Palette.yellow, in: Capsule())
                    Spacer(minLength: 8)
                    if !store.isPremium {
                        Text(ExamAllowance.started < Access.freeExams ? "1 безкоштовна спроба" : "Спробу використано")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.9))
                            .multilineTextAlignment(.trailing)
                    } else if let last = progress.exams.last {
                        Text(last.passed ? "Останній: складено" : "Останній: \(last.mistakes) \(Plural.mistakes(last.mistakes))")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.brandGradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: Tiles

    private var tiles: some View {
        let mistakes = progress.mistakes(in: openPool).count
        let due = progress.due(in: pool).count
        let hardCount = pool.filter(\.isHard).count
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            Button { app.selectedTab = .themes } label: {
                FeatureTile(title: "Теми", subtitle: "\(DataStore.shared.sections(for: app.category).count) тем бази ГСЦ",
                            symbol: "list.bullet.rectangle.fill", color: Palette.brand)
            }
            .buttonStyle(PressableStyle())

            NavigationLink(value: HomeRoute.mistakes) {
                FeatureTile(title: "Мої помилки", subtitle: mistakes == 0 ? "Поки немає" : "\(mistakes) на повторення",
                            symbol: "exclamationmark.bubble.fill", color: Palette.red)
            }
            .buttonStyle(PressableStyle())

            premiumTile(title: "Повторення", subtitle: store.isPremium ? (due == 0 ? "На сьогодні все" : "\(due) на сьогодні")
                                                                      : "Розумні інтервали",
                        symbol: "brain.head.profile", color: Palette.green) {
                AnyView(NavigationLink(value: HomeRoute.review) { tileLabel("Повторення", due == 0 ? "На сьогодні все" : "\(due) на сьогодні", "brain.head.profile", Palette.green) }
                    .buttonStyle(PressableStyle()))
            }

            premiumTile(title: "Марафон", subtitle: "Усі \(pool.count) \(Plural.questions(pool.count)) поспіль",
                        symbol: "figure.run", color: Palette.orange) {
                AnyView(Button { startMarathon() } label: {
                    tileLabel("Марафон", progress.marathonOrder.isEmpty ? "Усі \(pool.count) \(Plural.questions(pool.count)) поспіль"
                                                                       : "Продовжити з \(progress.marathonPosition + 1)",
                              "figure.run", Palette.orange)
                }
                .buttonStyle(PressableStyle()))
            }

            premiumTile(title: "Топ-\(hardCount) складних", subtitle: "Найхитріші питання",
                        symbol: "bolt.fill", color: .purple) {
                AnyView(Button { startHard() } label: {
                    tileLabel("Топ-\(hardCount) складних", "Найхитріші питання", "bolt.fill", .purple)
                }
                .buttonStyle(PressableStyle()))
            }

            premiumTile(title: "Статистика", subtitle: "Прогрес за темами", symbol: "chart.bar.fill", color: .teal) {
                AnyView(NavigationLink(value: HomeRoute.stats) {
                    tileLabel("Статистика", "Прогрес за темами", "chart.bar.fill", .teal)
                }
                .buttonStyle(PressableStyle()))
            }
        }
    }

    private var trainerTiles: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            premiumTile(title: "Тренажер знаків", subtitle: "Упізнай знак за 3 секунди", symbol: "bolt.circle.fill",
                        color: Palette.orange) {
                AnyView(NavigationLink(value: HomeRoute.signsTrainer) {
                    tileLabel("Тренажер знаків", "Упізнай знак за 3 секунди", "bolt.circle.fill", Palette.orange)
                }
                .buttonStyle(PressableStyle()))
            }

            premiumTile(title: "Перехрестя", subtitle: "Хто їде першим?", symbol: "arrow.triangle.merge",
                        color: .indigo) {
                AnyView(NavigationLink(value: HomeRoute.crossings) {
                    tileLabel("Перехрестя", "Хто їде першим?", "arrow.triangle.merge", .indigo)
                }
                .buttonStyle(PressableStyle()))
            }

        }
    }

    private func tileLabel(_ title: String, _ subtitle: String, _ symbol: String, _ color: Color) -> some View {
        FeatureTile(title: title, subtitle: subtitle, symbol: symbol, color: color)
    }

    /// The tile itself for Premium, a locked tile that opens the paywall otherwise.
    private func premiumTile(title: String, subtitle: String, symbol: String, color: Color,
                             unlocked: () -> AnyView) -> AnyView {
        if store.isPremium { return unlocked() }
        return AnyView(Button { app.showPaywall(.lockedFeature) } label: {
            FeatureTile(title: title, subtitle: subtitle, symbol: symbol, color: color, locked: true)
        }
        .buttonStyle(PressableStyle()))
    }

    private func startMarathon() {
        let ids = Set(pool.map(\.id))
        if progress.marathonOrder.isEmpty || !progress.marathonOrder.allSatisfy(ids.contains) {
            progress.marathonOrder = pool.map(\.id).shuffled()
            progress.marathonPosition = 0
            progress.saveMarathon()
        }
        app.session = SessionRequest(kind: .marathon, title: "Марафон", questionIds: progress.marathonOrder,
                                     startIndex: progress.marathonPosition)
    }

    private func startHard() {
        app.session = SessionRequest(kind: .hard, title: "Складні питання",
                                     questionIds: pool.filter(\.isHard).map(\.id).shuffled())
    }

    private var disclaimer: some View {
        Text("Питання й ілюстрації — з офіційної бази ГСЦ МВС (наказ № 225 від 29.10.2025). Застосунок незалежний і не є офіційним продуктом МВС.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)
    }
}

struct CategoryPickerSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(LicenseCategory.allCases) { category in
                Button {
                    app.category = category
                    AppAnalytics.log("category_change", ["category": category.rawValue])
                    dismiss()
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: category.symbol)
                            .font(.title3)
                            .foregroundStyle(Palette.brand)
                            .frame(width: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Категорія \(category.label)").font(.headline).foregroundStyle(.primary)
                            Text(category.subtitle).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if category == app.category {
                            Image(systemName: "checkmark").foregroundStyle(Palette.brand).font(.headline)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Категорія")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
