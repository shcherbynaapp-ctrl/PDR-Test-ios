import Foundation
import Observation
import StoreKit

/// Premium subscription (StoreKit 2). One subscription group with three
/// auto-renewable products; the free trial is set in App Store Connect as the
/// products' introductory offer.
@MainActor
@Observable
final class Store {
    static let productIds = [
        "com.ua.pdrtest.premium.week",
        "com.ua.pdrtest.premium.month",
        "com.ua.pdrtest.premium.year",
    ]

    enum LoadState: Equatable { case loading, loaded, failed }

    private(set) var products: [Product] = []
    private(set) var loadState: LoadState = .loading
    private(set) var isPremium: Bool
    /// An active subscription, as StoreKit reports it.
    private var purchased: Bool
    private(set) var activeProductId: String?
    private(set) var trialEligible: [String: Bool] = [:]
    var purchasing = false
    var message: String?

    private var updates: Task<Void, Never>?
    private static let cacheKey = "premiumCached"

    /// Tester tools exist only in Debug builds and in TestFlight builds made
    /// with the TESTER flag (TestFlight workflow, "tester_premium" input).
    /// The App Store build is compiled without them.
    #if DEBUG || TESTER
    static let testerToolsEnabled = true
    #else
    static let testerToolsEnabled = false
    #endif
    private static let testerKey = "testerPremium"

    /// Turns Premium on without a purchase, for testing. Always false in App Store builds.
    var testerPremium: Bool {
        didSet {
            UserDefaults.standard.set(testerPremium, forKey: Self.testerKey)
            updatePremium()
        }
    }

    init() {
        purchased = UserDefaults.standard.bool(forKey: Self.cacheKey)
        testerPremium = Self.testerToolsEnabled && UserDefaults.standard.bool(forKey: Self.testerKey)
        isPremium = false
        updatePremium()
        guard !ScreenshotMode.isOn else { return }
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                }
                await self?.refreshEntitlements()
            }
        }
        Task {
            await loadProducts()
            await refreshEntitlements()
        }
    }

    var weekly: Product? { products.first { $0.id.hasSuffix(".week") } }
    var monthly: Product? { products.first { $0.id.hasSuffix(".month") } }
    var yearly: Product? { products.first { $0.id.hasSuffix(".year") } }

    func loadProducts() async {
        loadState = .loading
        do {
            let loaded = try await Product.products(for: Self.productIds)
            products = loaded.sorted { $0.price < $1.price }
            for product in loaded {
                trialEligible[product.id] = await product.subscription?.isEligibleForIntroOffer ?? false
            }
            loadState = loaded.isEmpty ? .failed : .loaded
        } catch {
            loadState = .failed
        }
    }

    func refreshEntitlements() async {
        guard !ScreenshotMode.isOn else { return }
        var active: String?
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  Self.productIds.contains(transaction.productID),
                  transaction.revocationDate == nil else { continue }
            if let expiry = transaction.expirationDate, expiry < .now { continue }
            active = transaction.productID
        }
        activeProductId = active
        purchased = active != nil
        UserDefaults.standard.set(purchased, forKey: Self.cacheKey)
        updatePremium()
        AppAnalytics.setUserProperty(isPremium ? "premium" : "free", for: "plan")
    }

    private func updatePremium() {
        isPremium = ScreenshotMode.premium || purchased || (Self.testerToolsEnabled && testerPremium)
    }

    /// Returns true when the subscription is active after the purchase.
    @discardableResult
    func purchase(_ product: Product, source: String) async -> Bool {
        purchasing = true
        defer { purchasing = false }
        AppAnalytics.log("purchase_start", ["product": product.id, "source": source])
        do {
            let result = try await product.purchase()
            switch result {
            case .success(.verified(let transaction)):
                await transaction.finish()
                await refreshEntitlements()
                AppAnalytics.log("purchase_success", ["product": product.id, "source": source])
                return isPremium
            case .success(.unverified):
                message = "Не вдалося перевірити покупку. Спробуйте ще раз."
            case .pending:
                message = "Покупка очікує підтвердження. Преміум відкриється, щойно її схвалять."
            case .userCancelled:
                AppAnalytics.log("purchase_cancel", ["product": product.id, "source": source])
            @unknown default:
                break
            }
        } catch {
            message = "Покупка не вдалася: \(error.localizedDescription)"
            AppAnalytics.log("purchase_error", ["product": product.id])
        }
        return false
    }

    func restore() async {
        purchasing = true
        defer { purchasing = false }
        do {
            try await AppStore.sync()
        } catch {
            message = "Не вдалося зв'язатися з App Store. Перевірте інтернет і спробуйте ще раз."
            return
        }
        await refreshEntitlements()
        message = isPremium ? "Преміум відновлено." : "Активних підписок на цьому Apple ID не знайдено."
        AppAnalytics.log("restore", ["found": isPremium ? 1 : 0])
    }

    // MARK: Text helpers

    func periodName(_ product: Product) -> String {
        guard let period = product.subscription?.subscriptionPeriod else { return product.displayName }
        switch period.unit {
        case .day: return period.value == 7 ? "Тиждень" : "\(period.value) дн."
        case .week: return period.value == 1 ? "Тиждень" : "\(period.value) тижні"
        case .month: return period.value == 1 ? "Місяць" : "\(period.value) міс."
        case .year: return "Рік"
        @unknown default: return product.displayName
        }
    }

    func perPeriodSuffix(_ product: Product) -> String {
        switch product.subscription?.subscriptionPeriod.unit {
        case .week, .day: return "/тиждень"
        case .month: return "/місяць"
        case .year: return "/рік"
        default: return ""
        }
    }

    /// e.g. "3 дні безкоштовно" when the learner can still get the trial.
    func trialText(_ product: Product) -> String? {
        guard trialEligible[product.id] == true,
              let offer = product.subscription?.introductoryOffer,
              offer.paymentMode == .freeTrial else { return nil }
        let value = offer.period.value
        switch offer.period.unit {
        case .day: return "\(value) \(Plural.days(value)) безкоштовно"
        case .week: return value == 1 ? "Тиждень безкоштовно" : "\(value * 7) днів безкоштовно"
        case .month: return value == 1 ? "Місяць безкоштовно" : "\(value) міс. безкоштовно"
        case .year: return "Рік безкоштовно"
        @unknown default: return nil
        }
    }

    /// Year price per week, to compare plans.
    func weeklyEquivalent(_ product: Product) -> String? {
        guard let unit = product.subscription?.subscriptionPeriod.unit, unit == .year || unit == .month else { return nil }
        let weeks: Decimal = unit == .year ? 52 : Decimal(30) / 7
        return (product.price / weeks).formatted(product.priceFormatStyle) + "/тиж."
    }

    /// How much the year saves against paying weekly, in percent.
    func yearSavings() -> Int? {
        guard let week = weekly, let year = yearly, week.price > 0 else { return nil }
        let full = NSDecimalNumber(decimal: week.price * 52).doubleValue
        let paid = NSDecimalNumber(decimal: year.price).doubleValue
        guard full > paid else { return nil }
        return Int(((1 - paid / full) * 100).rounded())
    }
}

enum Plural {
    /// Ukrainian plural: 1 день, 2 дні, 5 днів.
    static func days(_ n: Int) -> String { form(n, "день", "дні", "днів") }
    static func questions(_ n: Int) -> String { form(n, "питання", "питання", "питань") }
    static func mistakes(_ n: Int) -> String { form(n, "помилка", "помилки", "помилок") }
    static func minutes(_ n: Int) -> String { form(n, "хвилина", "хвилини", "хвилин") }

    static func form(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        let n10 = n % 10, n100 = n % 100
        if n10 == 1 && n100 != 11 { return one }
        if (2...4).contains(n10) && !(12...14).contains(n100) { return few }
        return many
    }
}
