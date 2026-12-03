import Foundation

/// Exchange rates for expenses paid in another currency. Rates come from
/// open.er-api.com (free, no key, updated daily) and are cached in the app
/// group, so conversion works offline with the last known rate. A rate the
/// user typed in wins over the downloaded one.
enum CurrencyRates {
    static let didChange = Notification.Name("CurrencyRates.didChange")

    /// Offered first in the currency menu.
    static let common = ["EUR", "USD", "GBP", "CHF", "HUF", "BAM", "MKD", "BGN", "RON", "CZK",
                         "PLN", "TRY", "RUB", "GEL", "AED", "THB", "JPY", "CNY"]

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: WidgetShared.groupId) ?? .standard
    }
    private static let cacheKey = "fxCache"
    private static let overridesKey = "fxOverrides"
    private static let recentKey = "fxRecent"

    private struct Cache: Codable {
        var base: String
        var fetchedAt: Date
        /// Units of each currency per 1 base unit, as the API returns them.
        var rates: [String: Double]
    }

    // MARK: Base currency

    /// ISO code for the app's currency symbol: "RSD" → RSD, "€" → EUR.
    static func code(forSymbol symbol: String) -> String? {
        let s = symbol.trimmingCharacters(in: .whitespaces)
        let known: [String: String] = ["€": "EUR", "$": "USD", "£": "GBP", "₽": "RUB", "₺": "TRY",
                                       "¥": "JPY", "₴": "UAH", "₾": "GEL", "zł": "PLN", "kn": "EUR",
                                       "дин": "RSD", "din": "RSD", "din.": "RSD", "дин.": "RSD", "руб": "RUB", "р.": "RUB"]
        if let code = known[s.lowercased()] ?? known[s] { return code }
        let upper = s.uppercased()
        return upper.count == 3 && upper.allSatisfy(\.isLetter) ? upper : nil
    }

    // MARK: Rates

    /// How many base units one unit of `code` costs (1 EUR = 117.66 RSD).
    static func rate(of code: String, base: String) -> Decimal? {
        if code == base { return 1 }
        if let manual = overrides()["\(code)>\(base)"] { return manual }
        guard let cache = loadCache(), cache.base == base, let perBase = cache.rates[code], perBase > 0 else { return nil }
        return round(Decimal(1 / perBase), scale: 4)
    }

    static func isManual(_ code: String, base: String) -> Bool {
        overrides()["\(code)>\(base)"] != nil
    }

    static func lastUpdate(base: String) -> Date? {
        guard let cache = loadCache(), cache.base == base else { return nil }
        return cache.fetchedAt
    }

    /// Amount in base currency, rounded to cents.
    static func convert(_ amount: Decimal, from code: String, base: String) -> Decimal? {
        rate(of: code, base: base).map { round(amount * $0, scale: 2) }
    }

    /// Downloads fresh rates when the cache is missing, for another base, or older than 12 hours.
    static func refreshIfNeeded(base: String, force: Bool = false) async {
        if !force, let cache = loadCache(), cache.base == base,
           Date().timeIntervalSince(cache.fetchedAt) < 12 * 3600 { return }
        guard let url = URL(string: "https://open.er-api.com/v6/latest/\(base)") else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            struct Response: Decodable { let result: String; let base_code: String; let rates: [String: Double] }
            let response = try JSONDecoder().decode(Response.self, from: data)
            guard response.result == "success" else { return }
            let cache = Cache(base: response.base_code, fetchedAt: Date(), rates: response.rates)
            defaults.set(try? JSONEncoder().encode(cache), forKey: cacheKey)
            await MainActor.run { NotificationCenter.default.post(name: didChange, object: nil) }
        } catch {
            // Offline: keep using the cached rates.
        }
    }

    static func setManualRate(_ rate: Decimal?, for code: String, base: String) {
        var all = overrides()
        all["\(code)>\(base)"] = rate
        let raw = all.mapValues { "\(NSDecimalNumber(decimal: $0))" }
        defaults.set(raw, forKey: overridesKey)
        NotificationCenter.default.post(name: didChange, object: nil)
    }

    // MARK: Recent currencies

    static func recent() -> [String] {
        defaults.stringArray(forKey: recentKey) ?? []
    }

    static func markUsed(_ code: String) {
        var list = recent().filter { $0 != code }
        list.insert(code, at: 0)
        defaults.set(Array(list.prefix(5)), forKey: recentKey)
    }

    /// Recent first, then the common list, then every code the API knows.
    static func menuCodes(base: String) -> [String] {
        var seen = Set([base])
        let all = recent() + common + (loadCache()?.rates.keys.sorted() ?? [])
        return all.filter { seen.insert($0).inserted }
    }

    // MARK: Private

    private static func loadCache() -> Cache? {
        guard let data = defaults.data(forKey: cacheKey) else { return nil }
        return try? JSONDecoder().decode(Cache.self, from: data)
    }

    private static func overrides() -> [String: Decimal] {
        let raw = defaults.dictionary(forKey: overridesKey) as? [String: String] ?? [:]
        return raw.compactMapValues { Decimal(string: $0, locale: Locale(identifier: "en_US_POSIX")) }
    }

    private static func round(_ value: Decimal, scale: Int16) -> Decimal {
        (value as NSDecimalNumber).rounding(accordingToBehavior: NSDecimalNumberHandler(
            roundingMode: .plain, scale: scale, raiseOnExactness: false, raiseOnOverflow: false,
            raiseOnUnderflow: false, raiseOnDivideByZero: false)).decimalValue
    }
}

extension CurrencyRates {
    /// Turns a foreign amount into the base amount and notes the original
    /// ("Dinner · 25 EUR"). Base currency passes through unchanged.
    static func finalize(amount: Decimal, code: String?, base: String?, note: String) -> (Decimal, String)? {
        guard let code, let base, code != base else { return (amount, note) }
        guard let converted = convert(amount, from: code, base: base) else { return nil }
        markUsed(code)
        let original = "\(MoneyFormat.amount(amount)) \(code)"
        let trimmed = note.trimmingCharacters(in: .whitespaces)
        return (converted, trimmed.isEmpty ? original : "\(trimmed) · \(original)")
    }
}
