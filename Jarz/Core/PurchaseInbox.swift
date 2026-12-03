import Foundation

/// A card payment that arrived from the Shortcuts "Transaction" automation
/// without a jar: it waits on the dashboard until it's sorted.
struct PendingPurchase: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var amount: Decimal
    var merchant: String
    var date: Date
}

/// Merchant → jar rules and unsorted purchases. Kept in the app-group
/// defaults so the app, the widget extension and intents all see them.
enum PurchaseInbox {
    static let didChange = Notification.Name("PurchaseInbox.didChange")

    private static let rulesKey = "merchantRules"
    private static let pendingKey = "pendingPurchases"
    private static var defaults: UserDefaults {
        UserDefaults(suiteName: WidgetShared.groupId) ?? .standard
    }

    static func key(for merchant: String) -> String {
        merchant.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    // MARK: Rules

    /// Lowercased merchant → jar id.
    static func rules() -> [String: UUID] {
        let raw = defaults.dictionary(forKey: rulesKey) as? [String: String] ?? [:]
        return raw.compactMapValues(UUID.init(uuidString:))
    }

    static func rule(for merchant: String) -> UUID? {
        let key = key(for: merchant)
        return key.isEmpty ? nil : rules()[key]
    }

    static func remember(merchant: String, categoryId: UUID) {
        let key = key(for: merchant)
        guard !key.isEmpty else { return }
        var raw = defaults.dictionary(forKey: rulesKey) as? [String: String] ?? [:]
        raw[key] = categoryId.uuidString
        defaults.set(raw, forKey: rulesKey)
        notify()
    }

    static func forget(merchant: String) {
        var raw = defaults.dictionary(forKey: rulesKey) as? [String: String] ?? [:]
        raw[key(for: merchant)] = nil
        defaults.set(raw, forKey: rulesKey)
        notify()
    }

    // MARK: Unsorted purchases

    static func pending() -> [PendingPurchase] {
        guard let data = defaults.data(forKey: pendingKey) else { return [] }
        return ((try? JSONDecoder().decode([PendingPurchase].self, from: data)) ?? [])
            .sorted { $0.date > $1.date }
    }

    static func add(_ purchase: PendingPurchase) {
        write(pending() + [purchase])
    }

    static func remove(id: UUID) {
        write(pending().filter { $0.id != id })
    }

    private static func write(_ purchases: [PendingPurchase]) {
        defaults.set(try? JSONEncoder().encode(purchases), forKey: pendingKey)
        notify()
    }

    private static func notify() {
        NotificationCenter.default.post(name: didChange, object: nil)
    }
}
