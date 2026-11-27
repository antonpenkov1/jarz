import Foundation

/// Spending and income per jar over an arbitrary date range.
/// Spent = expenses, added = income allocations + money in. Transfers
/// between jars only move money around, so they count as neither.
struct PeriodReport: Equatable {
    struct Jar: Equatable {
        let category: BudgetCategory
        let spent: Decimal
        let added: Decimal
    }

    let from: Date
    let to: Date
    /// Jars with any spending or income in the range, biggest spending first.
    let jars: [Jar]

    var totalSpent: Decimal { jars.reduce(0) { $0 + $1.spent } }
    var totalAdded: Decimal { jars.reduce(0) { $0 + $1.added } }

    /// `from` and `to` are whole days, both included.
    static func build(_ history: [(BudgetCategory, [MoneyTransaction])],
                      from: Date, to: Date) -> PeriodReport {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: min(from, to))
        let lastDay = calendar.startOfDay(for: max(from, to))
        let end = calendar.date(byAdding: .day, value: 1, to: lastDay) ?? lastDay

        let jars = history.compactMap { category, transactions -> Jar? in
            let inRange = transactions.filter { $0.date >= start && $0.date < end }
            let spent = inRange.filter { $0.kind == .expense }.reduce(Decimal.zero) { $0 + $1.amount }
            let added = inRange.filter { $0.kind == .allocation || $0.kind == .topUp }
                .reduce(Decimal.zero) { $0 + $1.amount }
            guard spent > 0 || added > 0 else { return nil }
            return Jar(category: category, spent: spent, added: added)
        }
        .sorted { ($0.spent, $0.added) > ($1.spent, $1.added) }

        return PeriodReport(from: start, to: lastDay, jars: jars)
    }
}
