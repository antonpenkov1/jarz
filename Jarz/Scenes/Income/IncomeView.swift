import SwiftUI

@MainActor
protocol IncomeDisplayLogic: AnyObject {
    func displayPrepared(viewModel: Income.Prepare.ViewModel)
    func displaySaved(viewModel: Income.Save.ViewModel)
}

@MainActor
final class IncomeViewStore: ObservableObject, IncomeDisplayLogic {
    @Published var viewModel: Income.Prepare.ViewModel = .empty
    @Published var salaryText = ""
    @Published var amounts: [UUID: String] = [:]
    @Published var successMessage: String?
    @Published var templates: [IncomeTemplate] = IncomeTemplateStore.all()
    @Published var templateError: String?
    var interactor: IncomeBusinessLogic?

    func displayPrepared(viewModel: Income.Prepare.ViewModel) {
        self.viewModel = viewModel
        amounts = Dictionary(uniqueKeysWithValues: viewModel.rows.map { ($0.id, $0.prefillText) })
    }

    func displaySaved(viewModel: Income.Save.ViewModel) {
        successMessage = viewModel.message
        salaryText = ""
    }

    var allocatedTotal: Decimal {
        amounts.values.compactMap(MoneyFormat.parse).reduce(0, +)
    }

    var remaining: Decimal? {
        guard let salary = MoneyFormat.parse(salaryText) else { return nil }
        return salary - allocatedTotal
    }

    func apply(_ template: IncomeTemplate) {
        let filled = template.apply(salary: MoneyFormat.parse(salaryText),
                                    to: amounts, jarIds: viewModel.rows.map(\.id))
        guard let filled else {
            templateError = String(localized: "Enter the salary first: this template uses percents or the rest.")
            return
        }
        amounts = filled
        Haptics.tap()
    }

    func binding(for id: UUID) -> Binding<String> {
        Binding(
            get: { self.amounts[id] ?? "" },
            set: { self.amounts[id] = $0 }
        )
    }
}

@MainActor
enum IncomeConfigurator {
    static func makeView() -> IncomeView {
        let store = IncomeViewStore()
        let presenter = IncomePresenter()
        presenter.view = store
        store.interactor = IncomeInteractor(presenter: presenter, worker: .shared)
        return IncomeView(store: store)
    }
}

struct IncomeView: View {
    @StateObject private var store: IncomeViewStore
    @FocusState private var salaryFocused: Bool
    @State private var showTemplates = false

    init(store: IncomeViewStore) {
        _store = StateObject(wrappedValue: store)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    SectionLabel("Income")
                        .padding(.top, 20)

                    SectionLabel("Salary received")
                        .padding(.top, 36)
                    TextField("0", text: $store.salaryText)
                        .font(Theme.serif(52, .regular))
                        .keyboardType(.decimalPad)
                        .focused($salaryFocused)
                        .foregroundStyle(Theme.ink)
                        .padding(.top, 4)
                    Hairline()

                    templateChips
                        .padding(.top, 16)

                    SectionLabel("Distribute")
                        .padding(.top, 40)
                        .padding(.bottom, 4)

                    ForEach(store.viewModel.rows) { row in
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(row.name)
                                    .font(.system(size: 17))
                                    .foregroundStyle(Theme.ink)
                                if let hint = row.autoHint {
                                    Text(hint.uppercased())
                                        .font(.system(size: 10, weight: .semibold))
                                        .tracking(1.2)
                                        .foregroundStyle(Theme.accent)
                                }
                            }
                            Spacer()
                            TextField("0", text: store.binding(for: row.id))
                                .font(Theme.serif(18))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .foregroundStyle(Theme.ink)
                                .frame(maxWidth: 130)
                        }
                        .padding(.vertical, 15)
                        Hairline()
                    }

                    HStack(alignment: .firstTextBaseline) {
                        SectionLabel("Allocated")
                        Spacer()
                        AmountText(text: MoneyFormat.money(store.allocatedTotal, symbol: store.viewModel.currencySymbol))
                    }
                    .padding(.top, 28)

                    if let remaining = store.remaining {
                        HStack(alignment: .firstTextBaseline) {
                            SectionLabel("Left to allocate")
                            Spacer()
                            AmountText(
                                text: MoneyFormat.money(remaining, symbol: store.viewModel.currencySymbol),
                                color: remaining == 0 ? Theme.accent : (remaining < 0 ? Theme.negative : Theme.ink)
                            )
                        }
                        .padding(.top, 14)
                    }

                    CapsuleButton(title: "Add to balances", disabled: store.allocatedTotal <= 0) {
                        store.interactor?.save(request: .init(amounts: store.amounts))
                        Haptics.success()
                    }
                    .padding(.top, 32)
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 40)
            }
            .background(Theme.bg.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneButton()
            .onAppear {
                store.interactor?.prepare(request: .init())
                #if DEBUG
                // Screenshot hook: `-FocusSalary 1` opens the keyboard right away.
                if UserDefaults.standard.bool(forKey: "FocusSalary") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { salaryFocused = true }
                }
                // Screenshot hook: `-DemoIncome 1` fills the form with showcase numbers.
                if UserDefaults.standard.bool(forKey: "DemoIncome") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        store.salaryText = "150000"
                        let demo: [String: String] = ["Apartment": "40000", "Bills": "16000",
                                                      "Gifts": "3000", "Trips": "25000",
                                                      "Sport": "3500", "Savings": "12000",
                                                      "Clothes": "8000", "Skincare": "4500",
                                                      "Phone": "2000"]
                        for row in store.viewModel.rows {
                            if let amount = demo[row.name] {
                                store.amounts[row.id] = amount
                            }
                        }
                    }
                }
                #endif
            }
            .sheet(isPresented: $showTemplates, onDismiss: {
                store.templates = IncomeTemplateStore.all()
            }) {
                IncomeTemplatesSheet(
                    jars: store.viewModel.rows.map { .init(id: $0.id, name: $0.name) },
                    onDone: { showTemplates = false }
                )
            }
            .alert("Template", isPresented: Binding(
                get: { store.templateError != nil },
                set: { if !$0 { store.templateError = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(store.templateError ?? "")
            }
            .alert("Done", isPresented: Binding(
                get: { store.successMessage != nil },
                set: { if !$0 { store.successMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(store.successMessage ?? "")
            }
        }
        .tint(Theme.ink)
    }

    private var templateChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(store.templates) { template in
                    Button {
                        store.apply(template)
                    } label: {
                        Text(template.name)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .overlay(Capsule().stroke(Theme.accent, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    showTemplates = true
                } label: {
                    Label(store.templates.isEmpty ? "Add template" : "Templates",
                          systemImage: store.templates.isEmpty ? "plus" : "slider.horizontal.3")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 1)
        }
    }
}
