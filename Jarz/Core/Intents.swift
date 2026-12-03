import AppIntents
import Foundation

/// Logs an expense to the food jar. Powers the widget buttons and Siri.
struct LogFoodExpenseIntent: AppIntent {
    static var title: LocalizedStringResource = "Log food expense"
    static var description = IntentDescription("Adds an expense to your food jar.")

    @Parameter(title: "Amount", requestValueDialog: "How much did you spend on food?")
    var amount: Double

    init() {}

    init(amount: Double) {
        self.amount = amount
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let amount = self.amount
        let dialogText = await MainActor.run { () -> String in
            let worker = StorageWorker.shared
            let settings = worker.settings()
            guard let foodId = settings.foodCategoryId, amount > 0 else {
                return String(localized: "Set a daily food budget in Settings")
            }
            worker.addTransaction(categoryId: foodId, kind: .expense,
                                  amount: Decimal(amount), note: "", date: Date())
            let money = MoneyFormat.money(Decimal(amount), symbol: settings.currencySymbol)
            return String(localized: "Logged \(money) on food.")
        }
        return .result(dialog: IntentDialog(stringLiteral: dialogText))
    }
}

/// Answers "how much is left for food today".
struct FoodLeftIntent: AppIntent {
    static var title: LocalizedStringResource = "Food left today"
    static var description = IntentDescription("Tells you what's left to spend on food today.")

    init() {}

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let dialogText = await MainActor.run { () -> String in
            let worker = StorageWorker.shared
            let settings = worker.settings()
            guard let foodId = settings.foodCategoryId, settings.dailyFoodAmount > 0,
                  let plan = FoodMath.plan(balance: worker.balance(of: foodId),
                                           daily: settings.dailyFoodAmount,
                                           planEnd: settings.foodPlanEnd) else {
                return String(localized: "Set a daily food budget in Settings")
            }
            let money = MoneyFormat.money(max(0, plan.available), symbol: settings.currencySymbol)
            return String(localized: "Left for today: \(money)")
        }
        return .result(dialog: IntentDialog(stringLiteral: dialogText))
    }
}

/// A jar as Shortcuts sees it, so automations can pick one.
struct JarEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Jar"
    static var defaultQuery = JarQuery()

    let id: UUID
    let name: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

struct JarQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [JarEntity] {
        try await suggestedEntities().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [JarEntity] {
        await MainActor.run {
            StorageWorker.shared.sortedCategories().map { JarEntity(id: $0.id, name: $0.name) }
        }
    }
}

/// Logs a card payment to a jar. Built for the Shortcuts "Transaction"
/// automation (Wallet → Apple Pay): pass the Amount and Merchant, and the
/// jar is taken from the parameter, then from a remembered merchant rule,
/// then asked; if asking isn't possible the purchase waits as unsorted.
struct LogExpenseIntent: AppIntent {
    static var title: LocalizedStringResource = "Log expense"
    static var description = IntentDescription(
        "Adds an expense to a jar. Use it in a Wallet transaction automation to log Apple Pay payments automatically.")

    @Parameter(title: "Amount")
    var amount: Double

    @Parameter(title: "Merchant")
    var merchant: String?

    @Parameter(title: "Jar")
    var jar: JarEntity?

    @Parameter(title: "Currency", description: "Three-letter code like EUR, when the payment isn't in your main currency.")
    var currency: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$amount) at \(\.$merchant) to \(\.$jar)") {
            \.$currency
        }
    }

    init() {}

    func perform() async throws -> some IntentResult & ProvidesDialog {
        var amount = Decimal(string: String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), self.amount)) ?? 0
        let merchant = (self.merchant ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        var note = merchant
        let foreign = (currency ?? "").trimmingCharacters(in: .whitespaces).uppercased()
        let symbol = await MainActor.run { StorageWorker.shared.settings().currencySymbol }
        if !foreign.isEmpty, let base = CurrencyRates.code(forSymbol: symbol), foreign != base, amount > 0 {
            await CurrencyRates.refreshIfNeeded(base: base)
            guard let result = CurrencyRates.finalize(amount: amount, code: foreign, base: base, note: merchant) else {
                return .result(dialog: IntentDialog(stringLiteral: String(localized: "No \(foreign) rate yet. Open Jarz once while online.")))
            }
            (amount, note) = result
        }
        guard amount > 0 else {
            return .result(dialog: IntentDialog(stringLiteral: String(localized: "Nothing to log: the amount is zero.")))
        }

        var target = jar
        if target == nil, let ruleId = PurchaseInbox.rule(for: merchant) {
            target = try await JarQuery().entities(for: [ruleId]).first
        }
        if target == nil {
            let jars = try await JarQuery().suggestedEntities()
            do {
                let prompt = merchant.isEmpty
                    ? String(localized: "Which jar is this for?")
                    : String(localized: "Which jar is \(merchant) for?")
                target = try await $jar.requestDisambiguation(
                    among: jars, dialog: IntentDialog(stringLiteral: prompt))
                if let target, !merchant.isEmpty {
                    PurchaseInbox.remember(merchant: merchant, categoryId: target.id)
                }
            } catch {
                target = nil
            }
        }

        let chosen = target
        let finalNote = note
        let finalAmount = amount
        let dialogText = await MainActor.run { () -> String in
            let worker = StorageWorker.shared
            let symbol = worker.settings().currencySymbol
            let money = MoneyFormat.money(finalAmount, symbol: symbol)
            guard let target = chosen, worker.category(id: target.id) != nil else {
                PurchaseInbox.add(PendingPurchase(amount: finalAmount, merchant: merchant, date: Date()))
                return String(localized: "\(money) saved as unsorted. Pick a jar for it in Jarz.")
            }
            worker.addTransaction(categoryId: target.id, kind: .expense,
                                  amount: finalAmount, note: finalNote, date: Date())
            return String(localized: "Logged \(money) to \(target.name).")
        }
        return .result(dialog: IntentDialog(stringLiteral: dialogText))
    }
}
