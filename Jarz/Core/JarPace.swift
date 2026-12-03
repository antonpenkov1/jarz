import Foundation

/// "How much a day can this jar take until payday", for jars where that
/// makes sense (fun money, cafes). Opt-in per jar, stored on the device.
enum JarPace {
    struct Result: Equatable {
        let perDay: Decimal
        let payday: Date
        /// Spent share of the period's money is well ahead of the elapsed share of time.
        let isTooFast: Bool
    }

    /// Next payday estimated from history: the last income day plus the gap
    /// between the last two (one month when there is only one), rolled
    /// forward past today.
    static func nextPayday(incomeDays: [Date], now: Date = Date()) -> Date? {
        let calendar = Calendar.current
        let days = Set(incomeDays.map { calendar.startOfDay(for: $0) }).sorted(by: >)
        guard let last = days.first else { return nil }
        let today = calendar.startOfDay(for: now)
        var gap: DateComponents
        if days.count > 1, let d = calendar.dateComponents([.day], from: days[1], to: last).day, (7...45).contains(d) {
            gap = DateComponents(day: d)
        } else {
            gap = DateComponents(month: 1)
        }
        var next = calendar.date(byAdding: gap, to: last) ?? last
        var guardCount = 0
        while next <= today && guardCount < 60 {
            next = calendar.date(byAdding: gap, to: next) ?? today
            guardCount += 1
        }
        return next
    }

    /// - Parameters:
    ///   - transactions: the jar's history.
    ///   - lastPayday: start of the current period (latest income day).
    static func compute(balance: Decimal, transactions: [MoneyTransaction],
                        lastPayday: Date, nextPayday: Date, now: Date = Date()) -> Result? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let start = calendar.startOfDay(for: lastPayday)
        let end = calendar.startOfDay(for: nextPayday)
        guard end > today, end > start else { return nil }

        let daysLeft = max(1, calendar.dateComponents([.day], from: today, to: end).day ?? 1)
        let perDay = balance > 0 ? floor(balance / Decimal(daysLeft)) : 0

        let spent = transactions
            .filter { $0.kind == .expense && $0.date >= start }
            .reduce(Decimal.zero) { $0 + $1.amount }
        let funds = balance + spent
        let totalDays = max(1, calendar.dateComponents([.day], from: start, to: end).day ?? 1)
        let elapsedDays = (calendar.dateComponents([.day], from: start, to: today).day ?? 0) + 1
        var isTooFast = balance < 0
        if funds > 0, spent > 0 {
            let spentShare = (spent / funds as NSDecimalNumber).doubleValue
            let timeShare = Double(elapsedDays) / Double(totalDays)
            isTooFast = balance <= 0 || spentShare > timeShare + 0.15
        }
        return Result(perDay: perDay, payday: end, isTooFast: isTooFast)
    }

    private static func floor(_ value: Decimal) -> Decimal {
        (value as NSDecimalNumber).rounding(accordingToBehavior: NSDecimalNumberHandler(
            roundingMode: .down, scale: 0, raiseOnExactness: false, raiseOnOverflow: false,
            raiseOnUnderflow: false, raiseOnDivideByZero: false)).decimalValue
    }

    // MARK: Which jars show it

    private static let key = "paceJars"

    static func isEnabled(_ categoryId: UUID) -> Bool {
        (UserDefaults.standard.stringArray(forKey: key) ?? []).contains(categoryId.uuidString)
    }

    static func setEnabled(_ enabled: Bool, for categoryId: UUID) {
        var ids = Set(UserDefaults.standard.stringArray(forKey: key) ?? [])
        if enabled { ids.insert(categoryId.uuidString) } else { ids.remove(categoryId.uuidString) }
        UserDefaults.standard.set(Array(ids), forKey: key)
    }
}
