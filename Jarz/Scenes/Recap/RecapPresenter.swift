import Foundation

@MainActor
protocol RecapPresentationLogic {
    func presentRecap(response: Recap.Load.Response)
}

@MainActor
final class RecapPresenter: RecapPresentationLogic {
    weak var view: RecapDisplayLogic?

    private static func ratio(_ part: Decimal, of whole: Decimal) -> Double {
        guard whole > 0 else { return 0 }
        return (part as NSDecimalNumber).doubleValue / (whole as NSDecimalNumber).doubleValue
    }

    func presentRecap(response: Recap.Load.Response) {
        let symbol = response.currencySymbol
        let report = response.report
        let totalSpent = report.totalSpent
        let totalAdded = report.totalAdded
        let difference = totalAdded - totalSpent

        let rows = report.jars.map { jar in
            Recap.Load.ViewModel.Row(
                id: jar.category.id,
                name: jar.category.name,
                spentText: MoneyFormat.money(jar.spent, symbol: symbol),
                addedText: MoneyFormat.money(jar.added, symbol: symbol),
                spentShare: Self.ratio(jar.spent, of: totalSpent),
                hasSpending: jar.spent > 0
            )
        }

        var foodLine: String?
        if response.hasFoodPlan && response.foodTotalDays > 0 {
            foodLine = String(localized: "\(response.foodOnPlanDays) of \(response.foodTotalDays) days within the food budget")
        }

        var topSpendingLine: String?
        if let top = report.jars.first, top.spent > 0 {
            topSpendingLine = String(localized: "Most spent: \(top.category.name) — \(MoneyFormat.money(top.spent, symbol: symbol))")
        }

        let maxSpent = response.pastPeriods.map(\.spent).max() ?? 0
        let pastRows = response.pastPeriods.enumerated().map { index, period in
            Recap.Load.ViewModel.PastRow(
                id: index,
                rangeText: "\(FoodDay.dateText(period.start)) – \(FoodDay.dateText(period.end))",
                amountsText: "\(MoneyFormat.amount(period.spent)) / \(MoneyFormat.money(period.allocated, symbol: symbol))",
                barValue: Self.ratio(period.spent, of: maxSpent)
            )
        }

        view?.displayRecap(viewModel: .init(
            from: report.from,
            to: report.to,
            rangeText: "\(FoodDay.dateText(report.from)) – \(FoodDay.dateText(report.to))",
            totalSpentText: MoneyFormat.money(totalSpent, symbol: symbol),
            totalAddedText: MoneyFormat.money(totalAdded, symbol: symbol),
            differenceText: (difference > 0 ? "+" : "") + MoneyFormat.money(difference, symbol: symbol),
            differenceIsNegative: difference < 0,
            foodLine: foodLine,
            topSpendingLine: topSpendingLine,
            rows: rows,
            pastRows: pastRows,
            isEmpty: report.jars.isEmpty
        ))
    }
}
