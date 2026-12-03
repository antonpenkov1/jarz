import SwiftUI

@MainActor
protocol DashboardDisplayLogic: AnyObject {
    func displayDashboard(viewModel: Dashboard.Load.ViewModel)
}

@MainActor
final class DashboardViewStore: ObservableObject, DashboardDisplayLogic {
    @Published var viewModel: Dashboard.Load.ViewModel = .empty
    var interactor: DashboardBusinessLogic?

    func displayDashboard(viewModel: Dashboard.Load.ViewModel) {
        self.viewModel = viewModel
    }
}

@MainActor
enum DashboardConfigurator {
    static func makeView() -> DashboardView {
        let store = DashboardViewStore()
        let presenter = DashboardPresenter()
        presenter.view = store
        store.interactor = DashboardInteractor(presenter: presenter, worker: .shared)
        return DashboardView(store: store)
    }
}

struct DashboardView: View {
    @StateObject private var store: DashboardViewStore
    @State private var quickExpenseTarget: QuickExpenseTarget?
    @State private var showTransferSheet = false
    @State private var showRecap = false
    @State private var showFoodDetail = false
    @State private var showUnsorted = false
    @Environment(\.scenePhase) private var scenePhase

    private var transferOptions: [TransferSheet.JarOption] {
        var options: [TransferSheet.JarOption] = []
        if let food = store.viewModel.foodCard {
            options.append(.init(id: foodCategoryId, name: food.name))
        }
        options.append(contentsOf: store.viewModel.rows.map { .init(id: $0.id, name: $0.name) })
        return options
    }

    init(store: DashboardViewStore) {
        _store = StateObject(wrappedValue: store)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    SectionLabel("Jarz")
                        .padding(.top, 20)

                    if let food = store.viewModel.foodCard {
                        NavigationLink(value: foodCategoryId) {
                            heroSection(food)
                        }
                        .buttonStyle(.plain)
                        .simultaneousGesture(LongPressGesture(minimumDuration: 0.35).onEnded { _ in
                            quickExpenseTarget = QuickExpenseTarget(id: foodCategoryId, name: food.name)
                        })
                    }

                    if let unsortedText = store.viewModel.unsortedText {
                        Button {
                            showUnsorted = true
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "creditcard")
                                    .font(.system(size: 15, weight: .medium))
                                Text(unsortedText)
                                    .font(.system(size: 15, weight: .medium))
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                            .background(RoundedRectangle(cornerRadius: 12).stroke(Theme.accent, lineWidth: 1))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 28)
                    }

                    HStack {
                        SectionLabel("Jars")
                        Spacer()
                        Button {
                            showTransferSheet = true
                        } label: {
                            Text("Transfer")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    .padding(.top, 44)
                    .padding(.bottom, 4)

                    ForEach(store.viewModel.rows) { row in
                        NavigationLink(value: row.id) {
                            VStack(alignment: .leading, spacing: 0) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(row.name)
                                        .font(.system(size: 17))
                                        .foregroundStyle(Theme.ink)
                                    Spacer()
                                    AmountText(text: row.balanceText,
                                               color: row.isNegative ? Theme.negative : Theme.ink)
                                }
                                if let paceText = row.paceText {
                                    Text(paceText)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(row.paceIsWarning ? Theme.negative : Theme.secondary)
                                        .padding(.top, 6)
                                }
                                if let progress = row.goalProgress, let goalText = row.goalText {
                                    ProgressLine(progress: progress)
                                        .padding(.top, 10)
                                    Text(goalText)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(Theme.secondary)
                                        .padding(.top, 6)
                                }
                            }
                            .padding(.vertical, 17)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .simultaneousGesture(LongPressGesture(minimumDuration: 0.35).onEnded { _ in
                            quickExpenseTarget = QuickExpenseTarget(id: row.id, name: row.name)
                        })
                        Hairline()
                    }

                    HStack(alignment: .firstTextBaseline) {
                        SectionLabel("Total planned")
                        Spacer()
                        AmountText(text: store.viewModel.totalText, size: 20)
                    }
                    .padding(.top, 28)

                    Button {
                        showRecap = true
                    } label: {
                        HStack {
                            Text("Period recap")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Theme.accent)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 20)
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 40)
            }
            .background(Theme.bg.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { categoryId in
                CategoryDetailConfigurator.makeView(categoryId: categoryId)
            }
            .navigationDestination(isPresented: $showRecap) {
                RecapConfigurator.makeView()
            }
            .navigationDestination(isPresented: $showFoodDetail) {
                CategoryDetailConfigurator.makeView(categoryId: foodCategoryId)
            }
            .sheet(isPresented: $showTransferSheet) {
                TransferSheet(
                    jars: transferOptions,
                    onSave: { fromId, toId, amount in
                        store.interactor?.transfer(request: .init(
                            fromId: fromId, toId: toId, amount: amount))
                        showTransferSheet = false
                    },
                    onCancel: { showTransferSheet = false }
                )
            }
            .sheet(isPresented: $showUnsorted) {
                UnsortedPurchasesSheet(
                    jars: transferOptions,
                    currencySymbol: StorageWorker.shared.settings().currencySymbol,
                    onDone: { showUnsorted = false }
                )
            }
            .sheet(item: $quickExpenseTarget) { target in
                QuickExpenseSheet(
                    target: target,
                    onSave: { amount, note in
                        store.interactor?.addExpense(request: .init(
                            categoryId: target.id, amount: amount, note: note))
                        quickExpenseTarget = nil
                    },
                    onCancel: { quickExpenseTarget = nil }
                )
            }
            .onAppear {
                #if DEBUG
                // Screenshot hook: `-DemoFood carry|over|topup` builds a food
                // scenario through the real storage path.
                if let scenario = UserDefaults.standard.string(forKey: "DemoFood") {
                    seedFoodScenario(scenario)
                }
                // Screenshot hook: `-OpenTransfer 1` opens the transfer sheet.
                if UserDefaults.standard.bool(forKey: "OpenTransfer") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { showTransferSheet = true }
                }
                // Screenshot hook: `-OpenFood 1` pushes the food category screen.
                if UserDefaults.standard.bool(forKey: "OpenFood") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { showFoodDetail = true }
                }
                // Screenshot hook: `-OpenRecap 1` pushes the period recap.
                if UserDefaults.standard.bool(forKey: "OpenRecap") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { showRecap = true }
                }
                // Screenshot hook: `-QuickExpense 1` opens the quick sheet for food.
                if UserDefaults.standard.bool(forKey: "QuickExpense") {
                    let id = foodCategoryId
                    let name = StorageWorker.shared.category(id: id)?.name ?? "Food"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        quickExpenseTarget = QuickExpenseTarget(id: id, name: name)
                    }
                }
                #endif
                store.interactor?.load(request: .init())
            }
            .onReceive(NotificationCenter.default.publisher(for: StorageWorker.stateDidChange)) { _ in
                store.interactor?.load(request: .init())
            }
            .onReceive(NotificationCenter.default.publisher(for: PurchaseInbox.didChange)) { _ in
                store.interactor?.load(request: .init())
            }
            .onChange(of: scenePhase) { _, phase in
                // Payments may have been logged by Shortcuts while we were away.
                if phase == .active { store.interactor?.load(request: .init()) }
            }
        }
        .tint(Theme.ink)
    }

    // The food card links to the food category's detail screen. The id is not
    // part of the view model rows, so resolve it from settings directly.
    private var foodCategoryId: UUID {
        StorageWorker.shared.settings().foodCategoryId ?? UUID()
    }

    #if DEBUG
    private func seedFoodScenario(_ scenario: String) {
        let worker = StorageWorker.shared
        var settings = worker.settings()
        guard let foodId = settings.foodCategoryId else { return }
        for t in worker.transactions(categoryId: foodId) {
            worker.deleteTransaction(id: t.id)
        }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        settings.dailyFoodAmount = 1000
        switch scenario {
        case "carry": // income yesterday, underspent yesterday → today 1000 + 350
            worker.addTransaction(categoryId: foodId, kind: .allocation, amount: 30000, note: "Income", date: yesterday)
            worker.addTransaction(categoryId: foodId, kind: .expense, amount: 650, note: "Groceries", date: yesterday)
            settings.foodPlanEnd = calendar.date(byAdding: .day, value: 29, to: yesterday)
        case "over": // income today, blew 3500 today → money resumes in 3 days
            worker.addTransaction(categoryId: foodId, kind: .allocation, amount: 30000, note: "Income", date: today)
            worker.addTransaction(categoryId: foodId, kind: .expense, amount: 3500, note: "Feast", date: today)
            settings.foodPlanEnd = calendar.date(byAdding: .day, value: 29, to: today)
        case "topup": // money in lands on today, plan end untouched
            worker.addTransaction(categoryId: foodId, kind: .allocation, amount: 30000, note: "Income", date: today)
            worker.addTransaction(categoryId: foodId, kind: .topUp, amount: 2000, note: "Cashback", date: today)
            settings.foodPlanEnd = calendar.date(byAdding: .day, value: 29, to: today)
        case "spending": // two paydays and a month of spending across jars, for the recap
            let byName = Dictionary(uniqueKeysWithValues: worker.sortedCategories().map { ($0.name, $0.id) })
            for id in byName.values {
                for t in worker.transactions(categoryId: id) { worker.deleteTransaction(id: t.id) }
            }
            func daysAgo(_ n: Int) -> Date { calendar.date(byAdding: .day, value: -n, to: today)!.addingTimeInterval(13 * 3600) }
            for payday in [40, 10] {
                for (name, amount) in [("Food", 31000), ("Apartment", 40000), ("Bills", 16000),
                                       ("Gifts", 3000), ("Trips", 8000), ("Savings", 12000)] {
                    if let id = byName[name] {
                        worker.addTransaction(categoryId: id, kind: .allocation, amount: Decimal(amount),
                                              note: "Income", date: daysAgo(payday))
                    }
                }
            }
            let expenses: [(String, Int, Int)] = [
                ("Food", 1200, 2), ("Food", 950, 4), ("Food", 1800, 6), ("Food", 700, 9), ("Food", 2400, 15),
                ("Food", 1100, 22), ("Apartment", 40000, 8), ("Bills", 4200, 5), ("Bills", 3100, 25),
                ("Gifts", 2500, 3), ("Sport", 3500, 12), ("Clothes", 6400, 7), ("Phone", 1500, 18),
            ]
            let notes = ["Food": ["Lunch #cafe", "Groceries", "Dinner #cafe #friends", "Coffee #cafe", "Market", "Pizza #friends"],
                         "Gifts": ["Flowers for Ana #friends"], "Sport": ["Gym #sport"], "Clothes": ["Jacket #sale"]]
            var noteIndex: [String: Int] = [:]
            for (name, amount, ago) in expenses {
                if let id = byName[name] {
                    let list = notes[name] ?? [name]
                    let i = noteIndex[name, default: 0]
                    noteIndex[name] = i + 1
                    worker.addTransaction(categoryId: id, kind: .expense, amount: Decimal(amount),
                                          note: list[i % list.count], date: daysAgo(ago))
                }
            }
            for id in [byName["Clothes"], byName["Gifts"]].compactMap({ $0 }) { JarPace.setEnabled(true, for: id) }
            if PurchaseInbox.pending().isEmpty {
                PurchaseInbox.add(PendingPurchase(amount: 1290, merchant: "Maxi", date: Date().addingTimeInterval(-3600)))
                PurchaseInbox.add(PendingPurchase(amount: 450, merchant: "Gradska kafana", date: Date().addingTimeInterval(-600)))
            }
            if IncomeTemplateStore.all().isEmpty, let gifts = byName["Gifts"], let trips = byName["Trips"], let savings = byName["Savings"] {
                IncomeTemplateStore.save([IncomeTemplate(name: "Salary", lines: [gifts: "5%", trips: "10%"], restJarId: savings)])
            }
            if let gifts = byName["Gifts"], let savings = byName["Savings"] {
                worker.transfer(from: gifts, to: savings, amount: 500)
            }
            settings.foodPlanEnd = calendar.date(byAdding: .day, value: 20, to: today)
        case "broken": // deleted income row: horizon still stretched, today deep negative
            worker.addTransaction(categoryId: foodId, kind: .allocation, amount: 20600, note: "Income", date: today)
            settings.foodPlanEnd = calendar.date(byAdding: .day, value: 50, to: today)
        case "showcase": // marketing screenshots: every jar filled, healthy food day
            worker.addTransaction(categoryId: foodId, kind: .allocation, amount: 31000, note: "Income", date: yesterday)
            worker.addTransaction(categoryId: foodId, kind: .expense, amount: 650, note: "Groceries", date: yesterday)
            settings.foodPlanEnd = calendar.date(byAdding: .day, value: 30, to: yesterday)
            let amounts: [String: Decimal] = ["Apartment": 40000, "Bills": 16000, "Gifts": 3000,
                                              "Trips": 25000, "Sport": 3500, "Savings": 12000,
                                              "Clothes": 8000, "Skincare": 4500, "Phone": 2000]
            for category in worker.sortedCategories() where category.id != foodId {
                guard let amount = amounts[category.name] else { continue }
                for t in worker.transactions(categoryId: category.id) {
                    worker.deleteTransaction(id: t.id)
                }
                worker.addTransaction(categoryId: category.id, kind: .allocation,
                                      amount: amount, note: "Income", date: yesterday)
                if category.name == "Savings" {
                    worker.setGoal(categoryId: category.id, amount: 60000,
                                   date: calendar.date(byAdding: .month, value: 4, to: today))
                }
                if category.name == "Trips" {
                    worker.setGoal(categoryId: category.id, amount: 100000,
                                   date: calendar.date(byAdding: .month, value: 10, to: today))
                }
            }
        default:
            break
        }
        worker.saveSettings(settings)
    }
    #endif

    private func heroSection(_ food: Dashboard.Load.ViewModel.FoodCard) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(food.name)
                    .font(.system(size: 17))
                    .foregroundStyle(Theme.ink)
                Spacer()
                AmountText(text: food.balanceText, color: Theme.secondary)
            }
            .padding(.top, 40)

            Text(food.heroText)
                .font(Theme.serif(84, .regular))
                .foregroundStyle(food.isNegative ? Theme.negative : Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .padding(.top, 6)

            (Text(food.heroCaption)
                .foregroundColor(food.isNegative ? Theme.negative : Theme.secondary)
             + Text(food.heroCaptionDay)
                .foregroundColor(food.isDayAhead ? Theme.negative : Theme.secondary))
                .font(.system(size: 16))
                .padding(.bottom, 20)

            if !food.isNegative {
                ProgressLine(progress: food.dayProgress)
                Text(food.daysText)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 12)
            }
        }
        .contentShape(Rectangle())
    }
}
