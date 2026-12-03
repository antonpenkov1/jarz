import XCTest
@testable import Jarz

final class TagsTests: XCTestCase {
    func testExtractLowercasesAndDedupes() {
        XCTAssertEqual(Tags.extract("Lunch #Cafe with Ana #cafe #такси"), ["#cafe", "#такси"])
        XCTAssertEqual(Tags.extract("no tags here"), [])
    }

    func testToggleAddsAndRemoves() {
        XCTAssertEqual(Tags.toggle("#cafe", in: "Lunch"), "Lunch #cafe")
        XCTAssertEqual(Tags.toggle("#cafe", in: ""), "#cafe")
        XCTAssertEqual(Tags.toggle("#cafe", in: "Lunch #cafe"), "Lunch")
        // Doesn't eat a longer tag that starts the same way.
        XCTAssertEqual(Tags.toggle("#cafe", in: "Lunch #cafeteria"), "Lunch #cafeteria #cafe")
    }

    func testNormalize() {
        XCTAssertEqual(Tags.normalize(" Cafe "), "#cafe")
        XCTAssertEqual(Tags.normalize("#"), nil)
    }

    func testPeriodReportTagsAndDays() {
        let cal = Calendar.current
        func day(_ d: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 11, day: d, hour: 12))! }
        let food = BudgetCategory(name: "Food", order: 0)
        let fun = BudgetCategory(name: "Fun", order: 1)
        let history: [(BudgetCategory, [MoneyTransaction])] = [
            (food, [MoneyTransaction(categoryId: food.id, kind: .expense, amount: 800, note: "Lunch #cafe", date: day(2)),
                    MoneyTransaction(categoryId: food.id, kind: .expense, amount: 500, note: "Groceries", date: day(2))]),
            (fun, [MoneyTransaction(categoryId: fun.id, kind: .expense, amount: 1200, note: "#cafe #friends", date: day(4)),
                   MoneyTransaction(categoryId: fun.id, kind: .topUp, amount: 9999, note: "#cafe", date: day(4))]),
        ]
        let report = PeriodReport.build(history, from: day(1), to: day(5))
        XCTAssertEqual(report.tags.map(\.tag), ["#cafe", "#friends"])
        XCTAssertEqual(report.tags[0].spent, 2000)   // 800 + 1 200, the top-up isn't spending
        XCTAssertEqual(report.tags[0].count, 2)
        XCTAssertEqual(report.days.count, 5)
        XCTAssertEqual(report.days.map(\.spent), [0, 1300, 0, 1200, 0])
    }
}

final class JarPaceTests: XCTestCase {
    private let cal = Calendar.current
    private func day(_ m: Int, _ d: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: m, day: d))! }

    func testNextPaydayFromGap() {
        // Paid on 1 Nov and 15 Nov → every 14 days → next is 29 Nov.
        XCTAssertEqual(JarPace.nextPayday(incomeDays: [day(11, 1), day(11, 15)], now: day(11, 20)), day(11, 29))
        // One payday → a month later.
        XCTAssertEqual(JarPace.nextPayday(incomeDays: [day(11, 10)], now: day(11, 20)), day(12, 10))
        // Estimated day already passed → roll forward.
        XCTAssertEqual(JarPace.nextPayday(incomeDays: [day(10, 10)], now: day(11, 20)), day(12, 10))
    }

    func testPerDayAndWarning() {
        let fun = UUID()
        let spent = [MoneyTransaction(categoryId: fun, kind: .expense, amount: 7000, date: day(11, 3))]
        // 10 000 at start, 7 000 spent by day 5 of 30 → too fast; 3 000 over 25 days left.
        let r = JarPace.compute(balance: 3000, transactions: spent,
                                lastPayday: day(11, 1), nextPayday: day(12, 1), now: day(11, 6))!
        XCTAssertEqual(r.perDay, 120)
        XCTAssertTrue(r.isTooFast)
        let calm = JarPace.compute(balance: 9000, transactions: [MoneyTransaction(categoryId: fun, kind: .expense, amount: 1000, date: day(11, 3))],
                                   lastPayday: day(11, 1), nextPayday: day(12, 1), now: day(11, 6))!
        XCTAssertFalse(calm.isTooFast)
    }
}

final class IncomeTemplateTests: XCTestCase {
    func testPercentAmountAndRest() {
        let food = UUID(), gifts = UUID(), trips = UUID(), savings = UUID()
        var t = IncomeTemplate(name: "Salary")
        t.lines = [gifts: "5%", trips: "10000"]
        t.restJarId = savings
        let current = [food: "31000", gifts: "", trips: "", savings: ""]
        let out = t.apply(salary: 150000, to: current, jarIds: [food, gifts, trips, savings])!
        XCTAssertEqual(out[food], "31000")          // prefill untouched
        XCTAssertEqual(out[gifts], "7500")
        XCTAssertEqual(out[trips], "10000")
        XCTAssertEqual(out[savings], "101500")      // 150 000 − 31 000 − 7 500 − 10 000
    }

    func testNeedsSalary() {
        var t = IncomeTemplate(name: "x")
        t.lines = [UUID(): "5%"]
        XCTAssertNil(t.apply(salary: nil, to: [:], jarIds: []))
        let fixedOnly = IncomeTemplate(name: "y", lines: [UUID(): "3000"])
        XCTAssertNotNil(fixedOnly.apply(salary: nil, to: [:], jarIds: []))
    }
}

final class SeedDuplicatesTests: XCTestCase {
    private func jar(_ name: String, _ tx: Int, goal: Bool = false) -> SeedDuplicates.Jar {
        .init(id: UUID(), name: name, transactionCount: tx, hasGoal: goal)
    }

    func testDropsEmptyCopyNextToRealJar() {
        let real = jar("Gifts", 4), copy = jar("Gifts ", 0)
        XCTAssertEqual(SeedDuplicates.idsToDelete([real, copy], referenced: []), [copy.id])
    }

    func testKeepsTwoEmptyTwins() {
        // One of them may be a real jar whose history hasn't arrived yet.
        XCTAssertEqual(SeedDuplicates.idsToDelete([jar("Trips", 0), jar("Trips", 0)], referenced: []), [])
    }

    func testKeepsReferencedGoalAndUniqueJars() {
        let real = jar("Food", 10), settingsCopy = jar("Food", 0)
        let savings = jar("Savings", 3), goalCopy = jar("Savings", 0, goal: true)
        let lonely = jar("Phone", 0)
        let out = SeedDuplicates.idsToDelete([real, settingsCopy, savings, goalCopy, lonely],
                                             referenced: [settingsCopy.id])
        XCTAssertEqual(out, [])
    }
}
