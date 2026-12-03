import StoreKit
import SwiftUI

struct PaywallView: View {
    let request: PaywallRequest

    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var selectedId: String?
    @State private var appeared = false

    private let benefits: [(String, String, String)] = [
        ("square.stack.3d.up.fill", "Уся база питань ГСЦ", "Усі питання вашої категорії без обмежень"),
        ("stopwatch.fill", "Безліміт іспитів", "20 питань, 20 хвилин, до 2 помилок — як у сервісному центрі"),
        ("book.closed.fill", "Пояснення з пунктом ПДР", "Чому відповідь правильна — прямо з Правил"),
        ("brain.head.profile", "Розумне повторення", "Помилки повертаються саме тоді, коли починаєте забувати"),
        ("gauge.with.dots.needle.67percent", "Прогноз складання", "Шанс скласти іспит і слабкі теми"),
        ("arrow.triangle.merge", "Тренажери", "Знаки на швидкість і перехрестя: хто їде першим"),
        ("calendar.badge.clock", "Персональний план", "Що повторити сьогодні, нагадування і прогноз на дату іспиту"),
        ("flame.fill", "Марафон і топ-100 складних", "Усі питання поспіль і найхитріші з них"),
    ]

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView {
                VStack(spacing: 22) {
                    header
                    if let exam = request.exam { examSummary(exam) }
                    benefitList
                    plans
                    purchaseButton
                    legal
                }
                .padding(.horizontal, 20)
                .padding(.top, 28)
                .padding(.bottom, 24)
            }
            .background(Palette.background)

            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 34, height: 34)
                    .background(Palette.card, in: Circle())
            }
            .padding(14)
            .accessibilityLabel("Закрити")
        }
        .onAppear {
            AppAnalytics.log("paywall_view", ["source": request.source.rawValue])
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { appeared = true }
            if selectedId == nil { selectedId = store.yearly?.id ?? store.products.last?.id }
        }
        .onChange(of: store.products) { _, products in
            if selectedId == nil { selectedId = store.yearly?.id ?? products.last?.id }
        }
        .onChange(of: store.isPremium) { _, premium in
            if premium { dismiss() }
        }
        .alert("Покупки", isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })) {
            Button("OK") { store.message = nil }
        } message: {
            Text(store.message ?? "")
        }
    }

    private var headline: String {
        switch request.source {
        case .afterFirstExam: return "Складіть іспит з першого разу"
        case .secondExam: return "Безлімітні іспити"
        case .lockedTheme: return "Відкрийте всі питання"
        case .explanation: return "Розумійте, а не зубріть"
        default: return "ПДР Тест Преміум"
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            Image(systemName: "crown.fill")
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 84, height: 84)
                .background(Palette.premiumGradient, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: .orange.opacity(0.35), radius: 16, y: 8)
                .scaleEffect(appeared ? 1 : 0.6)
                .symbolEffect(.bounce, value: appeared)
            Text(headline)
                .font(.title.weight(.bold))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
            Text("Повна підготовка до теоретичного іспиту за актуальною базою питань ГСЦ МВС")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private func weakThemeNames(_ exam: ExamRecord) -> [String] {
        var counts: [String: Int] = [:]
        for (id, answer) in zip(exam.questionIds, exam.answers) {
            guard let answer, let q = DataStore.shared.questionsById[id], answer != q.correctIndex else { continue }
            counts[q.sectionId, default: 0] += 1
        }
        let ordered = counts.sorted { $0.value > $1.value }.prefix(3)
        return ordered.compactMap { DataStore.shared.sectionsById[$0.key]?.name }
    }

    private func examSummary(_ exam: ExamRecord) -> some View {
        let weak = weakThemeNames(exam)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: exam.passed ? "checkmark.seal.fill" : "xmark.octagon.fill")
                    .foregroundStyle(exam.passed ? Palette.green : Palette.red)
                Text(exam.passed ? "Ваш результат: \(exam.correct) з \(exam.questionIds.count) — складено"
                                 : "Ваш результат: \(exam.correct) з \(exam.questionIds.count) — не складено")
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !weak.isEmpty {
                Text("Варто підтягнути: " + weak.joined(separator: ", "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("У безкоштовній версії доступний один іспит. З Преміум — безліміт спроб і всі питання тем, де були помилки.")
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private var benefitList: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(benefits.enumerated()), id: \.offset) { index, item in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: item.0)
                        .font(.headline)
                        .foregroundStyle(Palette.brand)
                        .frame(width: 36, height: 36)
                        .background(Palette.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.1).font(.headline).fixedSize(horizontal: false, vertical: true)
                        Text(item.2).font(.subheadline).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 12)
                .animation(.spring(response: 0.5).delay(0.05 * Double(index)), value: appeared)
            }
        }
        .card()
    }

    @ViewBuilder
    private var plans: some View {
        if ScreenshotMode.isOn {
            demoPlans
        } else {
            storePlans
        }
    }

    @ViewBuilder
    private var storePlans: some View {
        switch store.loadState {
        case .loading where store.products.isEmpty:
            ProgressView().frame(maxWidth: .infinity, minHeight: 120)
        case .failed where store.products.isEmpty:
            VStack(spacing: 10) {
                Text("Не вдалося завантажити тарифи. Перевірте інтернет.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Спробувати ще раз") { Task { await store.loadProducts() } }
            }
            .card()
        default:
            VStack(spacing: 10) {
                ForEach(store.products.reversed(), id: \.id) { product in
                    planRow(product)
                }
            }
        }
    }

    private func planRow(_ product: Product) -> some View {
        let isYear = product.subscription?.subscriptionPeriod.unit == .year
        let trial = store.trialText(product)
        return Button {
            Haptics.tap()
            withAnimation(.spring(response: 0.3)) { selectedId = product.id }
        } label: {
            PlanRowLabel(title: store.periodName(product),
                         savings: isYear ? store.yearSavings() : nil,
                         note: trial ?? store.weeklyEquivalent(product),
                         noteIsTrial: trial != nil,
                         price: product.displayPrice + store.perPeriodSuffix(product),
                         selected: selectedId == product.id,
                         best: isYear)
        }
        .buttonStyle(PressableStyle())
    }

    /// Sample plans for App Store screenshots (the simulator has no products).
    private var demoPlans: some View {
        VStack(spacing: 10) {
            PlanRowLabel(title: "Рік", savings: 87, note: "3 дні безкоштовно", noteIsTrial: true,
                         price: "$12.99/рік", selected: true, best: true)
            PlanRowLabel(title: "Місяць", savings: nil, note: "$0.93/тиж.", noteIsTrial: false,
                         price: "$3.99/місяць", selected: false, best: false)
            PlanRowLabel(title: "Тиждень", savings: nil, note: nil, noteIsTrial: false,
                         price: "$1.99/тиждень", selected: false, best: false)
        }
    }

    private var selectedProduct: Product? {
        store.products.first { $0.id == selectedId }
    }

    private var purchaseButton: some View {
        VStack(spacing: 8) {
            Button {
                guard let product = selectedProduct else { return }
                Task {
                    if await store.purchase(product, source: request.source.rawValue) { dismiss() }
                }
            } label: {
                if store.purchasing {
                    ProgressView().tint(.white)
                } else {
                    Text(selectedProduct.flatMap { store.trialText($0) } != nil || ScreenshotMode.isOn
                         ? "Спробувати безкоштовно" : "Продовжити")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled((selectedProduct == nil && !ScreenshotMode.isOn) || store.purchasing)

            if let product = selectedProduct {
                Text(priceNote(product))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func priceNote(_ product: Product) -> String {
        let price = product.displayPrice + store.perPeriodSuffix(product)
        if let trial = store.trialText(product) {
            return "\(trial), потім \(price). Скасувати можна будь-коли."
        }
        return "\(price). Скасувати можна будь-коли."
    }

    private var legal: some View {
        VStack(spacing: 12) {
            Button("Відновити покупки") { Task { await store.restore() } }
                .font(.subheadline.weight(.semibold))
                .disabled(store.purchasing)
            Text("Підписка поновлюється автоматично, якщо її не скасувати щонайменше за 24 години до кінця періоду. Оплата знімається з вашого Apple ID після підтвердження покупки. Керувати підпискою й скасувати її можна в налаштуваннях Apple ID.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 16) {
                Button("Умови використання") { openURL(Links.terms) }
                Button("Конфіденційність") { openURL(Links.privacy) }
            }
            .font(.caption.weight(.semibold))
            Text("Застосунок незалежний і не пов'язаний з МВС України чи ГСЦ МВС.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }
}

struct PlanRowLabel: View {
    let title: String
    let savings: Int?
    let note: String?
    let noteIsTrial: Bool
    let price: String
    let selected: Bool
    let best: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(selected ? Palette.brand : Color.secondary)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(title).font(.headline).foregroundStyle(.primary)
                    if let savings {
                        Text("−\(savings)%")
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Palette.green, in: Capsule())
                    }
                }
                if let note {
                    Text(note)
                        .font(noteIsTrial ? .subheadline.weight(.semibold) : .subheadline)
                        .foregroundStyle(noteIsTrial ? Palette.green : Color.secondary)
                }
            }
            Spacer(minLength: 8)
            Text(price)
                .font(.headline.monospacedDigit())
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(16)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(selected ? Palette.brand : Color.clear, lineWidth: 2))
        .overlay(alignment: .topTrailing) {
            if best {
                Text("Найвигідніше")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Palette.brand, in: Capsule())
                    .offset(x: -12, y: -10)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
