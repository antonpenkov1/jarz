import SwiftUI

/// How to hook Apple Pay up through Shortcuts, plus the merchant → jar
/// rules Jarz has learned so far.
struct ApplePaySheet: View {
    let onDone: () -> Void

    @State private var rules: [(merchant: String, jar: String)] = []

    private let steps: [LocalizedStringKey] = [
        "Open the Shortcuts app, go to Automation and tap +.",
        "Choose Transaction, select your cards and pick Run Immediately.",
        "Create a new blank automation and add the Jarz action Log expense.",
        "Set Amount to Shortcut Input → Amount and Merchant to Shortcut Input → Merchant. Leave Jar empty.",
    ]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text("\(index + 1)")
                                .font(Theme.serif(17))
                                .foregroundStyle(Theme.accent)
                            Text(step)
                                .font(.system(size: 15))
                                .foregroundStyle(Theme.ink)
                        }
                        .listRowBackground(Theme.bg)
                    }
                    Button {
                        if let url = URL(string: "shortcuts://") { UIApplication.shared.open(url) }
                    } label: {
                        Label("Open Shortcuts", systemImage: "arrow.up.forward.app")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.accent)
                    }
                    .listRowBackground(Theme.bg)
                } header: {
                    Text("Setup, once")
                } footer: {
                    Text("After each Apple Pay payment Jarz asks which jar it belongs to and remembers the answer for that merchant. If it can't ask, the payment waits on the main screen as unsorted.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondary)
                }

                Section {
                    if rules.isEmpty {
                        Text("No merchants yet.")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.secondary)
                            .listRowBackground(Theme.bg)
                    }
                    ForEach(rules, id: \.merchant) { rule in
                        HStack {
                            Text(rule.merchant)
                                .font(.system(size: 16))
                                .foregroundStyle(Theme.ink)
                            Spacer()
                            Text(rule.jar)
                                .font(.system(size: 15))
                                .foregroundStyle(Theme.secondary)
                        }
                        .listRowBackground(Theme.bg)
                        .swipeActions {
                            Button("Forget", role: .destructive) {
                                PurchaseInbox.forget(merchant: rule.merchant)
                                reload()
                            }
                        }
                    }
                } header: {
                    Text("Remembered merchants")
                } footer: {
                    if !rules.isEmpty {
                        Text("Swipe left to forget a merchant; Jarz will ask again next time.")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.secondary)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Apple Pay")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { onDone() }
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.ink)
                }
            }
            .onAppear(perform: reload)
        }
    }

    private func reload() {
        let worker = StorageWorker.shared
        rules = PurchaseInbox.rules()
            .map { (merchant: $0.key, jar: worker.category(id: $0.value)?.name ?? "?") }
            .sorted { $0.merchant < $1.merchant }
    }
}
