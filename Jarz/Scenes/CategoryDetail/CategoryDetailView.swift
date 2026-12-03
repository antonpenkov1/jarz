import SwiftUI

@MainActor
protocol CategoryDetailDisplayLogic: AnyObject {
    func displayDetail(viewModel: CategoryDetail.Load.ViewModel)
}

@MainActor
final class CategoryDetailViewStore: ObservableObject, CategoryDetailDisplayLogic {
    @Published var viewModel: CategoryDetail.Load.ViewModel = .empty
    var interactor: CategoryDetailBusinessLogic?

    // Add/edit sheet state
    @Published var isSheetPresented = false
    @Published var editingTransactionId: UUID?
    @Published var formIsExpense = true
    @Published var formAmount = ""
    @Published var formNote = ""

    func displayDetail(viewModel: CategoryDetail.Load.ViewModel) {
        self.viewModel = viewModel
    }

    func presentAddSheet() {
        editingTransactionId = nil
        formIsExpense = true
        formAmount = ""
        formNote = ""
        isSheetPresented = true
    }

    func presentEditSheet(rowId: UUID) {
        guard let transaction = StorageWorker.shared.transaction(id: rowId) else { return }
        editingTransactionId = rowId
        formIsExpense = transaction.kind == .expense
        formAmount = MoneyFormat.amount(transaction.amount).replacingOccurrences(of: " ", with: "")
        formNote = transaction.note
        isSheetPresented = true
    }

    func submitForm() {
        interactor?.saveTransaction(request: .init(
            transactionId: editingTransactionId,
            isExpense: formIsExpense,
            amountText: formAmount,
            note: formNote
        ))
        isSheetPresented = false
    }
}

@MainActor
enum CategoryDetailConfigurator {
    static func makeView(categoryId: UUID) -> CategoryDetailView {
        let store = CategoryDetailViewStore()
        let presenter = CategoryDetailPresenter()
        presenter.view = store
        store.interactor = CategoryDetailInteractor(categoryId: categoryId, presenter: presenter, worker: .shared)
        return CategoryDetailView(store: store, categoryId: categoryId)
    }
}

struct CategoryDetailView: View {
    @StateObject private var store: CategoryDetailViewStore
    let categoryId: UUID

    init(store: CategoryDetailViewStore, categoryId: UUID) {
        _store = StateObject(wrappedValue: store)
        self.categoryId = categoryId
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 0) {
                    SectionLabel(store.viewModel.title)
                        .padding(.top, 8)
                    Text(store.viewModel.balanceText)
                        .font(Theme.serif(56, .regular))
                        .foregroundStyle(store.viewModel.isNegative ? Theme.negative : Theme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                        .padding(.top, 8)
                    if let foodLine = store.viewModel.foodLine {
                        Text(foodLine)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(store.viewModel.isNegative ? Theme.negative : Theme.accent)
                            .padding(.top, 6)
                    }
                    if let goalLine = store.viewModel.goalLine {
                        Text(goalLine)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.accent)
                            .padding(.top, 6)
                    }
                    if !store.viewModel.isFood {
                        Toggle(isOn: $paceOn) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Daily limit until payday")
                                    .font(.system(size: 15))
                                    .foregroundStyle(Theme.ink)
                                Text("Shown under the jar on the main screen")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.secondary)
                            }
                        }
                        .tint(Theme.accent)
                        .padding(.top, 18)
                        .onChange(of: paceOn) { _, on in
                            JarPace.setEnabled(on, for: categoryId)
                            NotificationCenter.default.post(name: StorageWorker.stateDidChange, object: nil)
                        }
                    }
                    if !store.viewModel.days.isEmpty {
                        HStack(spacing: 0) {
                            ForEach(store.viewModel.days) { day in
                                VStack(spacing: 4) {
                                    Text(day.weekday)
                                        .font(.system(size: 9, weight: .semibold))
                                        .tracking(0.8)
                                        .foregroundStyle(day.isToday ? Theme.ink : Theme.secondary)
                                    Text(day.amountText)
                                        .font(Theme.serif(13))
                                        .foregroundStyle(day.isMuted ? Theme.hairline
                                                         : (day.isToday ? Theme.ink : Theme.secondary))
                                        .strikethrough(day.isMuted, color: Theme.hairline)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.6)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                        .padding(.top, 18)
                    }
                    if store.viewModel.foodLine != nil {
                        Button {
                            showRealignConfirm = true
                        } label: {
                            Label("Recalculate from today", systemImage: "arrow.triangle.2.circlepath")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Theme.accent)
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 16)
                        .confirmationDialog(
                            "Recalculate from today?",
                            isPresented: $showRealignConfirm,
                            titleVisibility: .visible
                        ) {
                            Button("Recalculate") {
                                store.interactor?.realignFoodPlan(request: .init())
                                Haptics.success()
                            }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("The plan end date is recalculated from the current balance: today keeps at most one daily budget, the rest is spread over the following days.")
                        }
                    }
                    SectionLabel("History")
                        .padding(.top, 36)
                }
                .listRowBackground(Theme.bg)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: 28, bottom: 8, trailing: 28))
            }

            if filteredSections.isEmpty {
                Section {
                    Text("No operations yet")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.secondary)
                        .listRowBackground(Theme.bg)
                        .listRowInsets(EdgeInsets(top: 16, leading: 28, bottom: 16, trailing: 28))
                }
            }
            ForEach(filteredSections) { section in
                Section {
                    ForEach(section.rows) { row in
                        transactionRow(row)
                    }
                } header: {
                    SectionLabel(section.title)
                        .padding(.leading, 20)
                }
                .listRowBackground(Theme.bg)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.bg.ignoresSafeArea())
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .automatic),
                    prompt: Text("Search notes"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    store.presentAddSheet()
                } label: {
                    Image(systemName: "plus")
                        .fontWeight(.medium)
                        .foregroundStyle(Theme.ink)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showTransferSheet = true
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                        .fontWeight(.medium)
                        .foregroundStyle(Theme.ink)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    goalAmountText = store.viewModel.goalAmount.map {
                        MoneyFormat.amount($0).replacingOccurrences(of: " ", with: "")
                    } ?? ""
                    goalHasDate = store.viewModel.goalDate != nil
                    goalDate = store.viewModel.goalDate
                        ?? Calendar.current.date(byAdding: .month, value: 6, to: Date())!
                    showGoalSheet = true
                } label: {
                    Image(systemName: "scope")
                        .fontWeight(.medium)
                        .foregroundStyle(Theme.ink)
                }
            }
        }
        .sheet(isPresented: $store.isSheetPresented) {
            transactionSheet
                .onAppear { popularTags = StorageWorker.shared.popularTags() }
        }
        .undoToast(isPresented: $showUndoToast) {
            store.interactor?.undoDeleteTransaction()
        }
        .sheet(isPresented: $showGoalSheet) { goalSheet }
        .sheet(isPresented: $showTransferSheet) {
            TransferSheet(
                jars: StorageWorker.shared.sortedCategories()
                    .filter { $0.id != categoryId }
                    .map { .init(id: $0.id, name: $0.name) },
                fixedFrom: .init(id: categoryId, name: store.viewModel.title),
                onSave: { _, toId, amount in
                    store.interactor?.transfer(request: .init(toId: toId, amount: amount))
                    showTransferSheet = false
                },
                onCancel: { showTransferSheet = false }
            )
        }
        .onAppear {
            store.interactor?.load(request: .init())
            paceOn = JarPace.isEnabled(categoryId)
            #if DEBUG
            // Verification hook: `-RealignFood 1` runs the recalculate action.
            if UserDefaults.standard.bool(forKey: "RealignFood") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    store.interactor?.realignFoodPlan(request: .init())
                }
            }
            #endif
        }
    }

    @State private var showUndoToast = false
    @State private var showRealignConfirm = false
    @State private var showTransferSheet = false
    @State private var searchText = ""
    @State private var popularTags: [String] = []
    @State private var paceOn = false
    @State private var currency: String?
    private let baseCode = CurrencyRates.code(forSymbol: StorageWorker.shared.settings().currencySymbol)

    private var finalForm: (Decimal, String)? {
        guard let amount = MoneyFormat.parse(store.formAmount), amount > 0 else { return nil }
        let code = store.editingTransactionId == nil ? currency : nil
        return CurrencyRates.finalize(amount: amount, code: code, base: baseCode, note: store.formNote)
    }

    private var filteredSections: [CategoryDetail.Load.ViewModel.MonthSection] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return store.viewModel.sections }
        return store.viewModel.sections.compactMap { section in
            let rows = section.rows.filter {
                $0.note.localizedCaseInsensitiveContains(query)
            }
            return rows.isEmpty ? nil
                : .init(id: section.id, title: section.title, rows: rows)
        }
    }

    private func transactionRow(_ row: CategoryDetail.Load.ViewModel.Row) -> some View {
        Button {
            if row.isEditable { store.presentEditSheet(rowId: row.id) }
        } label: {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    if !row.note.isEmpty {
                        Text(Tags.attributed(row.note))
                            .font(.system(size: 16))
                            .foregroundStyle(Theme.ink)
                    }
                    if !row.kindLabel.isEmpty {
                        Text(row.kindLabel.uppercased())
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(1.5)
                            .foregroundStyle(Theme.accent)
                    }
                    Text(row.dateText)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondary)
                }
                Spacer()
                AmountText(text: row.amountText,
                           color: row.isExpense ? Theme.ink : Theme.accent)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .listRowBackground(Theme.bg)
        .listRowSeparatorTint(Theme.hairline)
        .listRowInsets(EdgeInsets(top: 8, leading: 28, bottom: 8, trailing: 28))
        .swipeActions {
            Button("Delete", role: .destructive) {
                store.interactor?.deleteTransaction(request: .init(transactionId: row.id))
                showUndoToast = true
            }
        }
    }
    @State private var showGoalSheet = false
    @State private var goalAmountText = ""
    @State private var goalHasDate = false
    @State private var goalDate = Date()

    private var goalSheet: some View {
        NavigationStack {
            VStack(spacing: 24) {
                VStack(spacing: 10) {
                    TextField("0", text: $goalAmountText)
                        .font(Theme.serif(52, .regular))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.ink)
                    Hairline()
                }

                Toggle(isOn: $goalHasDate) {
                    Text("Target date")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.ink)
                }
                .tint(Theme.accent)

                if goalHasDate {
                    DatePicker("", selection: $goalDate, in: Date()..., displayedComponents: .date)
                        .datePickerStyle(.compact)
                        .labelsHidden()
                }

                if store.viewModel.goalAmount != nil {
                    Button {
                        store.interactor?.setGoal(request: .init(amount: nil, date: nil))
                        showGoalSheet = false
                    } label: {
                        Text("Remove goal")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.negative)
                    }
                }

                Spacer()
            }
            .padding(28)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Goal")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDoneButton()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showGoalSheet = false }
                        .foregroundStyle(Theme.secondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let amount = MoneyFormat.parse(goalAmountText), amount > 0 {
                            store.interactor?.setGoal(request: .init(
                                amount: amount, date: goalHasDate ? goalDate : nil))
                            Haptics.success()
                        }
                        showGoalSheet = false
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.ink)
                    .disabled((MoneyFormat.parse(goalAmountText) ?? 0) <= 0)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private var transactionSheet: some View {
        NavigationStack {
            VStack(spacing: 28) {
                Picker("Type", selection: $store.formIsExpense) {
                    Text("Expense").tag(true)
                    Text("Money in").tag(false)
                }
                .pickerStyle(.segmented)

                VStack(spacing: 10) {
                    TextField("0", text: $store.formAmount)
                        .font(Theme.serif(52, .regular))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.ink)
                    Hairline()
                    if let baseCode, store.editingTransactionId == nil {
                        CurrencyLine(code: $currency, amountText: store.formAmount, base: baseCode)
                    }
                }

                AmountChips { value in
                    let current = MoneyFormat.parse(store.formAmount) ?? 0
                    store.formAmount = "\(NSDecimalNumber(decimal: current + value))"
                }

                TextField("Note or #tag (optional)", text: $store.formNote)
                    .font(.system(size: 16))
                    .multilineTextAlignment(.center)

                TagChips(note: $store.formNote, tags: popularTags)

                Spacer()
            }
            .padding(28)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(store.editingTransactionId == nil
                ? Text("New operation") : Text("Edit operation"))
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDoneButton()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { store.isSheetPresented = false }
                        .foregroundStyle(Theme.secondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let (amount, note) = finalForm else { return }
                        store.formAmount = "\(NSDecimalNumber(decimal: amount))"
                        store.formNote = note
                        currency = nil
                        store.submitForm()
                        Haptics.success()
                    }
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.ink)
                        .disabled(finalForm == nil)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
