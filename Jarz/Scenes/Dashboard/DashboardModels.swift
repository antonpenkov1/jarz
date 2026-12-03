import Foundation

enum Dashboard {
    enum AddExpense {
        struct Request {
            let categoryId: UUID
            let amount: Decimal
            let note: String
        }
    }

    enum Transfer {
        struct Request {
            let fromId: UUID
            let toId: UUID
            let amount: Decimal
        }
    }

    enum Load {
        struct Request {}

        struct Response {
            struct CategoryBalance {
                let category: BudgetCategory
                let balance: Decimal
                var pace: JarPace.Result? = nil
            }
            let food: CategoryBalance?
            let others: [CategoryBalance]
            let dailyFoodAmount: Decimal
            let foodPlanEnd: Date?
            let total: Decimal
            let currencySymbol: String
            let unsortedCount: Int
        }

        struct ViewModel {
            struct FoodCard {
                let name: String
                let balanceText: String
                /// Big serif numeral: what's left for the current day.
                let heroText: String
                let heroCaption: String
                /// Day phrase at the end of the caption ("today, 19 Jul" / "tomorrow, 20 Jul" / "22 Jul").
                let heroCaptionDay: String
                /// Today's budget is fully eaten — the remainder belongs to a future day.
                let isDayAhead: Bool
                let daysText: String
                let isNegative: Bool
                let dayProgress: Double
            }
            struct Row: Identifiable {
                let id: UUID
                let name: String
                let balanceText: String
                let isNegative: Bool
                /// 0…1 progress toward the jar's goal, when one is set.
                let goalProgress: Double?
                let goalText: String?
                /// "1 200 RSD a day until 15 Dec" for jars with the daily limit on.
                let paceText: String?
                let paceIsWarning: Bool
            }
            let foodCard: FoodCard?
            let rows: [Row]
            let totalText: String
            /// "2 unsorted payments" when Apple Pay purchases wait for a jar.
            let unsortedText: String?

            static let empty = ViewModel(foodCard: nil, rows: [], totalText: "", unsortedText: nil)
        }
    }
}
