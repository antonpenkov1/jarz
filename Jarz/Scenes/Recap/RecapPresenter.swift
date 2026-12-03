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

        let tagRows = report.tags.map { tag in
            Recap.Load.ViewModel.TagRow(
                tag: tag.tag,
                spentText: MoneyFormat.money(tag.spent, symbol: symbol),
                countText: String(localized: "\(tag.count) times"),
                share: Self.ratio(tag.spent, of: totalSpent)
            )
        }

        // Day bars; past ~2 months they'd be hairlines, so switch to weeks.
        var bars: [Recap.Load.ViewModel.Bar] = []
        let calendar = Calendar.current
        if report.days.count > 62 {
            var weeks: [(Date, Decimal)] = []
            for day in report.days {
                let week = calendar.dateInterval(of: .weekOfYear, for: day.date)?.start ?? day.date
                if let last = weeks.last, last.0 == week {
                    weeks[weeks.count - 1].1 += day.spent
                } else {
                    weeks.append((week, day.spent))
                }
            }
            bars = weeks.enumerated().map { .init(id: $0.offset, date: $0.element.0,
                                                  value: (($0.element.1) as NSDecimalNumber).doubleValue, isWeek: true) }
        } else {
            bars = report.days.enumerated().map { .init(id: $0.offset, date: $0.element.date,
                                                        value: ($0.element.spent as NSDecimalNumber).doubleValue, isWeek: false) }
        }
        var peakLine: String?
        if let peak = report.days.max(by: { $0.spent < $1.spent }), peak.spent > 0 {
            peakLine = String(localized: "Most spent on \(FoodDay.dateText(peak.date)): \(MoneyFormat.money(peak.spent, symbol: symbol))")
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
            tagRows: tagRows,
            bars: report.totalSpent > 0 ? bars : [],
            peakLine: peakLine,
            pastRows: pastRows,
            isEmpty: report.jars.isEmpty
        ))
    }
}
