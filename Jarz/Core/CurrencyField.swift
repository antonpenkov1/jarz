import SwiftUI

/// Currency switch under an amount field. Base currency means no
/// conversion; any other currency shows the converted sum and the rate,
/// which can be corrected by tapping it.
struct CurrencyLine: View {
    @Binding var code: String?
    let amountText: String
    let base: String

    @State private var tick = 0
    @State private var editingRate = false
    @State private var rateText = ""

    var body: some View {
        VStack(spacing: 8) {
            Menu {
                Button(base) { code = nil }
                Divider()
                ForEach(CurrencyRates.menuCodes(base: base), id: \.self) { c in
                    Button(c) { code = c }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(code ?? base)
                        .font(.system(size: 13, weight: .semibold))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                }
                .foregroundStyle(code == nil ? Theme.secondary : Theme.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .overlay(Capsule().stroke(code == nil ? Theme.hairline : Theme.accent, lineWidth: 1))
            }

            if let code {
                Button {
                    rateText = CurrencyRates.rate(of: code, base: base).map { "\(NSDecimalNumber(decimal: $0))" } ?? ""
                    editingRate = true
                } label: {
                    conversionText(code)
                        .font(.system(size: 13))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(.plain)
                .id(tick)
            }
        }
        .task { await CurrencyRates.refreshIfNeeded(base: base) }
        .onReceive(NotificationCenter.default.publisher(for: CurrencyRates.didChange)) { _ in tick += 1 }
        .alert("Rate", isPresented: $editingRate) {
            TextField("0", text: $rateText)
                .keyboardType(.decimalPad)
            Button("Save") {
                if let code, let rate = MoneyFormat.parse(rateText), rate > 0 {
                    CurrencyRates.setManualRate(rate, for: code, base: base)
                }
            }
            if let code, CurrencyRates.isManual(code, base: base) {
                Button("Use the downloaded rate") {
                    CurrencyRates.setManualRate(nil, for: code, base: base)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("How many \(base) is 1 \(code ?? "")")
        }
    }

    private func conversionText(_ code: String) -> Text {
        guard let rate = CurrencyRates.rate(of: code, base: base) else {
            return Text("No rate yet. Tap to enter it.").foregroundColor(Theme.negative)
        }
        let rateLine = "1 \(code) = \(MoneyFormat.amount(rate)) \(base)"
            + (CurrencyRates.isManual(code, base: base) ? String(localized: " · your rate") : "")
        guard let amount = MoneyFormat.parse(amountText), amount > 0,
              let converted = CurrencyRates.convert(amount, from: code, base: base) else {
            return Text(rateLine).foregroundColor(Theme.secondary)
        }
        return Text("≈ \(MoneyFormat.amount(converted)) \(base)").foregroundColor(Theme.ink)
            + Text("\n" + rateLine).foregroundColor(Theme.secondary)
    }
}
