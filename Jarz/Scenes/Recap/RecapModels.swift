import Foundation

enum Recap {
    enum Load {
        struct Request {
            /// nil = since the latest payday (start of this month if there was none) …
            var from: Date?
            /// … through today.
            var to: Date?
        }

        struct Response {
            struct PastPeriod {
                let start: Date
                let end: Date
                let spent: Decimal
                let allocated: Decimal
            }
            let report: PeriodReport
            let foodOnPlanDays: Int
            let foodTotalDays: Int
            let hasFoodPlan: Bool
            /// Closed payday-to-payday periods, most recent first.
            let pastPeriods: [PastPeriod]
            let currencySymbol: String
        }

        struct ViewModel {
            struct Row: Identifiable {
                let id: UUID
                let name: String
                let spentText: String
                let addedText: String
                /// Share of the period's total spending, 0…1.
                let spentShare: Double
                /// Income-only jars are hidden while income is switched off.
                let hasSpending: Bool
            }
            struct TagRow: Identifiable {
                var id: String { tag }
                let tag: String
                let spentText: String
                let countText: String
                let share: Double
            }
            struct Bar: Identifiable {
                let id: Int
                let date: Date
                let value: Double
                /// Bars stand for whole weeks on long ranges.
                let isWeek: Bool
            }
            struct PastRow: Identifiable {
                let id: Int
                let rangeText: String
                let amountsText: String
                /// 0…1 relative to the biggest period, drives the bar chart.
                let barValue: Double
            }
            let from: Date
            let to: Date
            let rangeText: String
            let totalSpentText: String
            let totalAddedText: String
            let differenceText: String
            let differenceIsNegative: Bool
            let foodLine: String?
            let topSpendingLine: String?
            let rows: [Row]
            let tagRows: [TagRow]
            let bars: [Bar]
            /// "Most spent on 12 Nov: 4 200 RSD"
            let peakLine: String?
            let pastRows: [PastRow]
            let isEmpty: Bool

            static let empty = ViewModel(
                from: Date(), to: Date(), rangeText: "", totalSpentText: "", totalAddedText: "",
                differenceText: "", differenceIsNegative: false, foodLine: nil,
                topSpendingLine: nil, rows: [], tagRows: [], bars: [], peakLine: nil,
                pastRows: [], isEmpty: true)
        }
    }
}
