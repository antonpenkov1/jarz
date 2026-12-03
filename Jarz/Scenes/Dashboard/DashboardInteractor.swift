import Foundation

@MainActor
protocol DashboardBusinessLogic {
    func load(request: Dashboard.Load.Request)
    func addExpense(request: Dashboard.AddExpense.Request)
    func transfer(request: Dashboard.Transfer.Request)
}

@MainActor
final class DashboardInteractor: DashboardBusinessLogic {
    private let presenter: DashboardPresentationLogic
    private let worker: StorageWorker

    init(presenter: DashboardPresentationLogic, worker: StorageWorker) {
        self.presenter = presenter
        self.worker = worker
    }

    func addExpense(request: Dashboard.AddExpense.Request) {
        worker.addTransaction(
            categoryId: request.categoryId,
            kind: .expense,
            amount: request.amount,
            note: request.note,
            date: Date()
        )
        load(request: .init())
    }

    func transfer(request: Dashboard.Transfer.Request) {
        worker.transfer(from: request.fromId, to: request.toId, amount: request.amount)
        load(request: .init())
    }

    func load(request: Dashboard.Load.Request) {
        let settings = worker.settings()
        let categories = worker.sortedCategories()

        var food: Dashboard.Load.Response.CategoryBalance?
        var others: [Dashboard.Load.Response.CategoryBalance] = []

        let history = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, worker.transactions(categoryId: $0.id)) })
        let incomeDays = history.values.flatMap { $0 }.filter { $0.kind == .allocation }.map(\.date)
        let lastPayday = incomeDays.max()
        let nextPayday = JarPace.nextPayday(incomeDays: incomeDays)

        for category in categories {
            var entry = Dashboard.Load.Response.CategoryBalance(
                category: category,
                balance: worker.balance(of: category.id)
            )
            if JarPace.isEnabled(category.id), let lastPayday, let nextPayday {
                entry.pace = JarPace.compute(balance: entry.balance,
                                             transactions: history[category.id] ?? [],
                                             lastPayday: lastPayday, nextPayday: nextPayday)
            }
            if category.id == settings.foodCategoryId && settings.dailyFoodAmount > 0 {
                food = entry
            } else {
                others.append(entry)
            }
        }

        let response = Dashboard.Load.Response(
            food: food,
            others: others,
            dailyFoodAmount: settings.dailyFoodAmount,
            foodPlanEnd: settings.foodPlanEnd,
            total: worker.totalBalance(),
            currencySymbol: settings.currencySymbol,
            unsortedCount: PurchaseInbox.pending().count
        )
        presenter.presentDashboard(response: response)
    }
}
