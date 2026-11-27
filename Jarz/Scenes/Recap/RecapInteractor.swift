import Foundation

@MainActor
protocol RecapBusinessLogic {
    func load(request: Recap.Load.Request)
}

@MainActor
final class RecapInteractor: RecapBusinessLogic {
    private let presenter: RecapPresentationLogic
    private let worker: StorageWorker

    init(presenter: RecapPresentationLogic, worker: StorageWorker) {
        self.presenter = presenter
        self.worker = worker
    }

    func load(request: Recap.Load.Request) {
        let settings = worker.settings()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let history = worker.sortedCategories().map { ($0, worker.transactions(categoryId: $0.id)) }
        let allTransactions = history.flatMap { $0.1 }

        let incomeDays = Set(allTransactions
            .filter { $0.kind == .allocation }
            .map { calendar.startOfDay(for: $0.date) })
            .sorted(by: >)
        let defaultFrom = incomeDays.first
            ?? calendar.date(from: calendar.dateComponents([.year, .month], from: today))
            ?? today
        let report = PeriodReport.build(history,
                                        from: request.from ?? defaultFrom,
                                        to: request.to ?? today)

        // Food discipline over the range (future days don't count yet).
        var foodOnPlanDays = 0
        var foodTotalDays = 0
        if let foodId = settings.foodCategoryId, settings.dailyFoodAmount > 0,
           let foodTransactions = history.first(where: { $0.0.id == foodId })?.1 {
            var day = report.from
            while day <= min(report.to, today) {
                let nextDay = calendar.date(byAdding: .day, value: 1, to: day) ?? today
                let spentThatDay = foodTransactions
                    .filter { $0.kind == .expense && $0.date >= day && $0.date < nextDay }
                    .reduce(Decimal.zero) { $0 + $1.amount }
                foodTotalDays += 1
                if spentThatDay <= settings.dailyFoodAmount { foodOnPlanDays += 1 }
                day = nextDay
            }
        }

        // Closed periods: consecutive pairs of distinct income days (newest first).
        var pastPeriods: [Recap.Load.Response.PastPeriod] = []
        for (index, start) in incomeDays.enumerated() where index > 0 {
            let end = incomeDays[index - 1]
            let lastDay = calendar.date(byAdding: .day, value: -1, to: end) ?? end
            let period = PeriodReport.build(history, from: start, to: lastDay)
            pastPeriods.append(.init(start: start, end: end,
                                     spent: period.totalSpent, allocated: period.totalAdded))
            if pastPeriods.count == 6 { break }
        }

        presenter.presentRecap(response: .init(
            report: report,
            foodOnPlanDays: foodOnPlanDays,
            foodTotalDays: foodTotalDays,
            hasFoodPlan: settings.foodCategoryId != nil && settings.dailyFoodAmount > 0,
            pastPeriods: pastPeriods,
            currencySymbol: settings.currencySymbol
        ))
    }
}
