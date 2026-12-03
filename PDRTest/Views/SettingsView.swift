import StoreKit
import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(ProgressStore.self) private var progress
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @AppStorage("haptics") private var haptics = true
    @AppStorage(PrefKeys.appearance) private var appearance = AppearanceMode.system.rawValue
    @AppStorage(PrefKeys.textSize) private var textSize = TextSizeMode.system.rawValue
    @AppStorage(PrefKeys.instantAnswers) private var instantAnswers = true
    @AppStorage(CloudSync.enabledKey) private var icloudSync = true
    @State private var confirmReset = false
    @State private var manageSubscriptions = false
    @State private var showCategory = false
    @State private var editingDate = false

    var body: some View {
        NavigationStack {
            List {
                Section { premiumCard }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)

                if Store.testerToolsEnabled { testerSection }

                Section {
                    NavigationLink { AchievementsView() } label: {
                        LevelCard(level: Achievements.level(progress))
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                Section("Навчання") {
                    Button { showCategory = true } label: {
                        row("Категорія", value: app.category.label, symbol: app.category.symbol)
                    }
                    DatePicker(selection: Binding(get: { app.examDate ?? .now.addingTimeInterval(14 * 86_400) },
                                                  set: { app.examDate = $0 }),
                               in: Date.now..., displayedComponents: .date) {
                        Label("Дата іспиту", systemImage: "calendar")
                    }
                    if app.examDate != nil {
                        Button("Прибрати дату іспиту", role: .destructive) { app.examDate = nil }
                    }
                    NavigationLink { PlanView() } label: {
                        Label("План і нагадування", systemImage: "bell.badge")
                    }
                    Picker(selection: $instantAnswers) {
                        Text("Одразу").tag(true)
                        Text("Наприкінці").tag(false)
                    } label: {
                        Label("Правильна відповідь", systemImage: "checkmark.circle")
                    }
                    Toggle(isOn: $haptics) { Label("Вібрація", systemImage: "iphone.radiowaves.left.and.right") }
                    if store.isPremium {
                        Toggle(isOn: $icloudSync) { Label("Синхронізація через iCloud", systemImage: "icloud") }
                            .onChange(of: icloudSync) { _, on in CloudSync.shared.setActive(on && store.isPremium) }
                    } else {
                        Button { app.showPaywall(.lockedFeature) } label: {
                            HStack {
                                Label("Синхронізація через iCloud", systemImage: "icloud").foregroundStyle(.primary)
                                Spacer()
                                PremiumBadge(small: true)
                            }
                        }
                    }
                    NavigationLink {
                        if store.isPremium { StatsView() } else { lockedStats }
                    } label: {
                        Label("Статистика", systemImage: "chart.bar.fill")
                    }
                }

                Section {
                    Picker(selection: $appearance) {
                        ForEach(AppearanceMode.allCases) { Text($0.title).tag($0.rawValue) }
                    } label: {
                        Label("Тема", systemImage: "circle.lefthalf.filled")
                    }
                    Picker(selection: $textSize) {
                        ForEach(TextSizeMode.allCases) { Text($0.title).tag($0.rawValue) }
                    } label: {
                        Label("Розмір тексту", systemImage: "textformat.size")
                    }
                } header: {
                    Text("Вигляд")
                } footer: {
                    Text("«Наприкінці» — як на іспиті: правильні відповіді видно лише після завершення тренування.")
                }

                Section("Підписка") {
                    Button { Task { await store.restore() } } label: {
                        Label("Відновити покупки", systemImage: "arrow.clockwise")
                    }
                    .disabled(store.purchasing)
                    if store.isPremium {
                        Button { manageSubscriptions = true } label: {
                            Label("Керувати підпискою", systemImage: "creditcard")
                        }
                    }
                }

                Section("Підтримка") {
                    Button { requestReview(); ReviewPolicy.finished() } label: {
                        Label("Оцінити застосунок", systemImage: "star.fill")
                    }
                    Button { openURL(Links.support) } label: { Label("Допомога і зворотний зв'язок", systemImage: "questionmark.circle") }
                    Button { openURL(Links.privacy) } label: { Label("Політика конфіденційності", systemImage: "hand.raised") }
                    Button { openURL(Links.terms) } label: { Label("Умови використання", systemImage: "doc.text") }
                    Button { openURL(Links.officialSource) } label: { Label("Офіційне джерело: hsc.gov.ua", systemImage: "building.columns") }
                }

                Section {
                    Button("Скинути прогрес", role: .destructive) { confirmReset = true }
                }

                Section {
                    aboutText
                }
            }
            .navigationTitle("Профіль")
            .sheet(isPresented: $showCategory) { CategoryPickerSheet() }
            .manageSubscriptionsSheet(isPresented: $manageSubscriptions)
            .confirmationDialog("Скинути весь прогрес?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Скинути", role: .destructive) {
                    progress.reset()
                    AppAnalytics.log("progress_reset")
                }
            } message: {
                Text("Відповіді, помилки, повторення й історія іспитів будуть видалені. Підписка залишиться.")
            }
            .alert("Покупки", isPresented: Binding(get: { store.message != nil && app.paywall == nil },
                                                   set: { if !$0 { store.message = nil } })) {
                Button("OK") { store.message = nil }
            } message: {
                Text(store.message ?? "")
            }
        }
    }

    private func row(_ title: String, value: String, symbol: String) -> some View {
        HStack {
            Label(title, systemImage: symbol).foregroundStyle(.primary)
            Spacer()
            Text(value).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    /// Only in Debug and tester TestFlight builds, never in the App Store build.
    private var testerSection: some View {
        @Bindable var store = store
        return Section {
            Toggle(isOn: $store.testerPremium) {
                Label("Преміум без покупки", systemImage: "wrench.and.screwdriver.fill")
            }
        } header: {
            Text("Тестування")
        } footer: {
            Text("Є лише в тестовій збірці, щоб перевірити Преміум. У версії з App Store цього перемикача немає.")
        }
    }

    private var premiumCard: some View {
        Group {
            if store.isPremium {
                HStack(spacing: 14) {
                    Image(systemName: "crown.fill").font(.title2).foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .background(Palette.premiumGradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Преміум активний").font(.headline)
                        Text("Усі питання, безліміт іспитів і пояснення відкриті.")
                            .font(.subheadline).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .card()
            } else {
                Button { app.showPaywall(.settings) } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "crown.fill").font(.title2).foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                            .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Отримати Преміум").font(.headline).foregroundStyle(.white)
                            Text("Усі питання вашої категорії, безліміт іспитів, пояснення і прогноз")
                                .font(.subheadline).foregroundStyle(.white.opacity(0.9))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").foregroundStyle(.white.opacity(0.8))
                    }
                    .padding(16)
                    .background(Palette.premiumGradient, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(PressableStyle())
            }
        }
    }

    private var lockedStats: some View {
        VStack(spacing: 18) {
            EmptyStateView(symbol: "chart.bar.fill", title: "Статистика в Преміум",
                           text: "Прогрес за кожною темою, історія іспитів і шанс скласти іспит.")
            Button("Відкрити Преміум") { app.showPaywall(.lockedFeature) }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal)
        }
    }

    private var aboutText: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Про застосунок").font(.headline)
            Text("ПДР Тест — незалежний застосунок для підготовки до теоретичного іспиту. Він не є офіційним продуктом і не пов'язаний з МВС України, ГСЦ МВС чи сервісними центрами.")
            Text("Питання, відповіді й ілюстрації — з офіційних матеріалів ГСЦ МВС (наказ № 225 від 29.10.2025), підготовлених для навчання проєктом pdr-test (Brut322, MIT). Текст ПДР — постанова КМУ № 1306. Зображення знаків — Wikimedia Commons. Попри перевірки, можливі неточності: у разі розбіжностей правильним є офіційне джерело hsc.gov.ua.")
            Text("Версія \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") (\(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""))")
                .foregroundStyle(.secondary)
        }
        .font(.footnote)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 4)
    }
}
