import SwiftUI

struct QuickExpenseTarget: Identifiable {
    let id: UUID
    let name: String
}

/// Long-press on a jar row opens this: amount, optional note, save.
/// Two taps fewer than going through the category screen.
struct QuickExpenseSheet: View {
    let target: QuickExpenseTarget
    let onSave: (Decimal, String) -> Void
    let onCancel: () -> Void

    @State private var amountText = ""
    @State private var note = ""
    @FocusState private var amountFocused: Bool
    @State private var popularTags: [String] = StorageWorker.shared.popularTags()
    @State private var currency: String?
    private let baseCode = CurrencyRates.code(forSymbol: StorageWorker.shared.settings().currencySymbol)

    private var finalAmount: (Decimal, String)? {
        guard let amount = MoneyFormat.parse(amountText), amount > 0 else { return nil }
        return CurrencyRates.finalize(amount: amount, code: currency, base: baseCode, note: note)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                VStack(spacing: 10) {
                    TextField("0", text: $amountText)
                        .font(Theme.serif(52, .regular))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.ink)
                        .focused($amountFocused)
                    Hairline()
                    if let baseCode {
                        CurrencyLine(code: $currency, amountText: amountText, base: baseCode)
                    }
                }

                AmountChips { value in
                    let current = MoneyFormat.parse(amountText) ?? 0
                    amountText = "\(NSDecimalNumber(decimal: current + value))"
                }

                TextField("Note or #tag (optional)", text: $note)
                    .font(.system(size: 16))
                    .multilineTextAlignment(.center)

                TagChips(note: $note, tags: popularTags)

                Spacer()
            }
            .padding(28)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Spend from \(target.name)")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDoneButton()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onCancel() }
                        .foregroundStyle(Theme.secondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let (amount, finalNote) = finalAmount {
                            onSave(amount, finalNote)
                            Haptics.success()
                        }
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.ink)
                    .disabled(finalAmount == nil)
                }
            }
            .onAppear {
                #if DEBUG
                // Screenshot hook: `-DemoCurrency EUR` pre-fills 25 in that currency.
                if let demo = UserDefaults.standard.string(forKey: "DemoCurrency") {
                    currency = demo
                    amountText = "25"
                }
                #endif
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { amountFocused = true }
            }
        }
        .presentationDetents([.medium])
    }
}
