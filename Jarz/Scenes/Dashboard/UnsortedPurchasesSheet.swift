import SwiftUI

/// Apple Pay payments that came in through Shortcuts without a jar.
/// Picking a jar logs the expense on the purchase date and, if asked,
/// remembers the merchant so the next payment there is sorted by itself.
struct UnsortedPurchasesSheet: View {
    let jars: [TransferSheet.JarOption]
    let currencySymbol: String
    let onDone: () -> Void

    @State private var purchases: [PendingPurchase] = PurchaseInbox.pending()
    @State private var rememberMerchant = true

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle(isOn: $rememberMerchant) {
                        Text("Remember the jar for this merchant")
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.ink)
                    }
                    .tint(Theme.accent)
                    .listRowBackground(Theme.bg)
                }
                Section {
                    ForEach(purchases) { purchase in
                        HStack(alignment: .center) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(purchase.merchant.isEmpty ? String(localized: "Card payment") : purchase.merchant)
                                    .font(.system(size: 16))
                                    .foregroundStyle(Theme.ink)
                                Text(Self.dateFormatter.string(from: purchase.date))
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.secondary)
                            }
                            Spacer()
                            AmountText(text: MoneyFormat.money(purchase.amount, symbol: currencySymbol))
                            Menu {
                                ForEach(jars) { jar in
                                    Button(jar.name) { assign(purchase, to: jar.id) }
                                }
                            } label: {
                                Text("Jar")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Theme.accent)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Capsule().stroke(Theme.accent, lineWidth: 1))
                            }
                            .padding(.leading, 8)
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(Theme.bg)
                        .swipeActions {
                            Button("Delete", role: .destructive) {
                                PurchaseInbox.remove(id: purchase.id)
                                reload()
                            }
                        }
                    }
                } footer: {
                    Text("Swipe left to drop a payment you don't want to log.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondary)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Unsorted payments")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { onDone() }
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.ink)
                }
            }
        }
    }

    private func assign(_ purchase: PendingPurchase, to jarId: UUID) {
        StorageWorker.shared.addTransaction(categoryId: jarId, kind: .expense, amount: purchase.amount,
                                            note: purchase.merchant, date: purchase.date)
        if rememberMerchant && !purchase.merchant.isEmpty {
            PurchaseInbox.remember(merchant: purchase.merchant, categoryId: jarId)
        }
        PurchaseInbox.remove(id: purchase.id)
        Haptics.success()
        reload()
        if purchases.isEmpty { onDone() }
    }

    private func reload() {
        purchases = PurchaseInbox.pending()
    }
}
