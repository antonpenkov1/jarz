import XCTest
@testable import Jarz

final class PeriodReportTests: XCTestCase {
    private func day(_ d: Int, hour: Int = 12) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: d, hour: hour))!
    }

    private let food = BudgetCategory(name: "Food", order: 0)
    private let gifts = BudgetCategory(name: "Gifts", order: 1)
    private let savings = BudgetCategory(name: "Savings", order: 2)

    private func tx(_ category: BudgetCategory, _ kind: TransactionKind, _ amount: Decimal, _ date: Date) -> MoneyTransaction {
        MoneyTransaction(categoryId: category.id, kind: kind, amount: amount, date: date)
    }

    private var history: [(BudgetCategory, [MoneyTransaction])] {
        [
            (food, [
                tx(food, .allocation, 30000, day(1, hour: 9)),
                tx(food, .expense, 1200, day(1, hour: 0)),   // first minute-ish of the range start
                tx(food, .expense, 900, day(10, hour: 23)),  // last hours of the range end
                tx(food, .expense, 5000, day(11)),           // after the range
                tx(food, .topUp, 2000, day(5)),
            ]),
            (gifts, [
                tx(gifts, .expense, 3000, day(7)),
                tx(gifts, .transferOut, 1000, day(8)),       // moved to Savings, not spent
            ]),
            (savings, [
                tx(savings, .transferIn, 1000, day(8)),      // moved in, not income
            ]),
        ]
    }

    func testRangeIsWholeDaysInclusive() {
        let report = PeriodReport.build(history, from: day(1, hour: 18), to: day(10, hour: 1))
        let foodJar = report.jars.first { $0.category.id == food.id }!
        XCTAssertEqual(foodJar.spent, 2100)       // 1 200 + 900, not the 11th
        XCTAssertEqual(foodJar.added, 32000)      // income + money in
    }

    func testTransfersAreNeitherSpendingNorIncome() {
        let report = PeriodReport.build(history, from: day(1), to: day(30))
        XCTAssertNil(report.jars.first { $0.category.id == savings.id })
        XCTAssertEqual(report.jars.first { $0.category.id == gifts.id }?.spent, 3000)
        XCTAssertEqual(report.totalSpent, 7100 + 3000)
        XCTAssertEqual(report.totalAdded, 32000)
    }

    func testBiggestSpendingFirstAndReversedRangeIsFixed() {
        let report = PeriodReport.build(history, from: day(10), to: day(1))
        XCTAssertEqual(report.jars.map(\.category.name), ["Gifts", "Food"])
        XCTAssertTrue(Calendar.current.isDate(report.from, inSameDayAs: day(1)))
        XCTAssertTrue(Calendar.current.isDate(report.to, inSameDayAs: day(10)))
    }

    func testEmptyRange() {
        let report = PeriodReport.build(history, from: day(20), to: day(25))
        XCTAssertTrue(report.jars.isEmpty)
        XCTAssertEqual(report.totalSpent, 0)
    }
}
