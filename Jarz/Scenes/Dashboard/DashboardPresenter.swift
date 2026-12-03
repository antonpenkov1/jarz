import Foundation

@MainActor
protocol DashboardPresentationLogic {
    func presentDashboard(response: Dashboard.Load.Response)
}

@MainActor
final class DashboardPresenter: DashboardPresentationLogic {
    weak var view: DashboardDisplayLogic?

    func presentDashboard(response: Dashboard.Load.Response) {
        let symbol = response.currencySymbol

        var foodCard: Dashboard.Load.ViewModel.FoodCard?
        if let food = response.food,
           let plan = FoodMath.plan(balance: food.balance, daily: response.dailyFoodAmount,
                                    planEnd: response.foodPlanEnd) {
            let isNegative = food.balance < 0
            let daily = response.dailyFoodAmount
            let progress = plan.available > 0
                ? min(1, (plan.available as NSDecimalNumber).doubleValue / (daily as NSDecimalNumber).doubleValue)
                : 0

            foodCard = Dashboard.Load.ViewModel.FoodCard(
                name: food.category.name,
                balanceText: MoneyFormat.money(food.balance, symbol: symbol),
                heroText: MoneyFormat.amount(isNegative ? food.balance : plan.available),
                heroCaption: isNegative
                    ? String(localized: "over budget")
                    : String(localized: "\(symbol) left for "),
                heroCaptionDay: isNegative ? "" : FoodDay.phrase(for: plan.dayDate),
                isDayAhead: !isNegative && plan.isAhead,
                daysText: isNegative
                    ? ""
                    : (plan.daysLeft > 0
                        ? String(localized: "+\(plan.daysLeft) days · until \(FoodDay.dateText(plan.planEnd))")
                        : String(localized: "last plan day · until \(FoodDay.dateText(plan.planEnd))")),
                isNegative: isNegative,
                dayProgress: progress
            )
        }

        let rows = response.others.map { entry -> Dashboard.Load.ViewModel.Row in
            var goalProgress: Double?
            var goalText: String?
            if let goal = entry.category.goalAmount, goal > 0 {
                let balance = max(0, entry.balance)
                goalProgress = min(1, (balance as NSDecimalNumber).doubleValue
                                   / (goal as NSDecimalNumber).doubleValue)
                var text = "\(MoneyFormat.amount(balance)) / \(MoneyFormat.money(goal, symbol: symbol))"
                if let date = entry.category.goalDate {
                    text += String(localized: " · by \(FoodDay.dateText(date))")
                    let remaining = goal - entry.balance
                    let months = max(1, (Calendar.current.dateComponents(
                        [.month], from: Date(), to: date).month ?? 0) + 1)
                    if remaining > 0 {
                        // Whole units, rounded up so the pace actually reaches the goal.
                        let perMonth = (remaining / Decimal(months) as NSDecimalNumber)
                            .rounding(accordingToBehavior: NSDecimalNumberHandler(
                                roundingMode: .up, scale: 0, raiseOnExactness: false,
                                raiseOnOverflow: false, raiseOnUnderflow: false,
                                raiseOnDivideByZero: false))
                            .decimalValue
                        text += String(localized: " · \(MoneyFormat.amount(perMonth))/mo")
                    }
                }
                goalText = text
            }
            var paceText: String?
            if let pace = entry.pace {
                let money = MoneyFormat.money(pace.perDay, symbol: symbol)
                paceText = String(localized: "\(money) a day until \(FoodDay.dateText(pace.payday))")
                if pace.isTooFast {
                    paceText! += String(localized: " · spending fast")
                }
            }
            return Dashboard.Load.ViewModel.Row(
                id: entry.category.id,
                name: entry.category.name,
                balanceText: MoneyFormat.money(entry.balance, symbol: symbol),
                isNegative: entry.balance < 0,
                goalProgress: goalProgress,
                goalText: goalText,
                paceText: paceText,
                paceIsWarning: entry.pace?.isTooFast ?? false
            )
        }

        let viewModel = Dashboard.Load.ViewModel(
            foodCard: foodCard,
            rows: rows,
            totalText: MoneyFormat.money(response.total, symbol: symbol),
            unsortedText: response.unsortedCount > 0
                ? String(localized: "\(response.unsortedCount) unsorted payments")
                : nil
        )
        view?.displayDashboard(viewModel: viewModel)
    }
}
