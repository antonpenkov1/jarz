import Foundation

/// A saved way to split a salary: "Gifts 5%, Trips 10%, the rest to Savings".
/// Each line is either a percent of the salary ("5%") or a fixed amount
/// ("3000"). Jars the template doesn't mention keep what the form already
/// has (the food, rent and bills prefills).
struct IncomeTemplate: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    /// Jar id → "5%" or "3000".
    var lines: [UUID: String] = [:]
    /// Gets whatever is left of the salary after every other jar.
    var restJarId: UUID?

    var needsSalary: Bool {
        restJarId != nil || lines.values.contains { $0.contains("%") }
    }

    enum Rule: Equatable {
        case percent(Decimal)
        case amount(Decimal)
    }

    static func parse(_ text: String) -> Rule? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if trimmed.hasSuffix("%") {
            guard let p = MoneyFormat.parse(String(trimmed.dropLast())), p > 0 else { return nil }
            return .percent(p)
        }
        guard let a = MoneyFormat.parse(trimmed), a > 0 else { return nil }
        return .amount(a)
    }

    /// Fills the form. Returns nil when the template needs a salary and there is none.
    func apply(salary: Decimal?, to current: [UUID: String], jarIds: [UUID]) -> [UUID: String]? {
        if needsSalary && (salary ?? 0) <= 0 { return nil }
        var result = current
        for id in jarIds where id != restJarId {
            guard let text = lines[id], let rule = Self.parse(text) else { continue }
            switch rule {
            case .percent(let p): result[id] = Self.text(Self.floor((salary ?? 0) * p / 100))
            case .amount(let a): result[id] = Self.text(a)
            }
        }
        if let rest = restJarId, let salary {
            let others = jarIds.filter { $0 != rest }
                .compactMap { result[$0].flatMap(MoneyFormat.parse) }
                .reduce(0, +)
            result[rest] = Self.text(max(0, salary - others))
        }
        return result
    }

    private static func text(_ value: Decimal) -> String {
        value == 0 ? "" : "\(NSDecimalNumber(decimal: value))"
    }

    private static func floor(_ value: Decimal) -> Decimal {
        (value as NSDecimalNumber).rounding(accordingToBehavior: NSDecimalNumberHandler(
            roundingMode: .down, scale: 0, raiseOnExactness: false, raiseOnOverflow: false,
            raiseOnUnderflow: false, raiseOnDivideByZero: false)).decimalValue
    }
}

enum IncomeTemplateStore {
    private static let key = "incomeTemplates"

    static func all() -> [IncomeTemplate] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([IncomeTemplate].self, from: data)) ?? []
    }

    static func save(_ templates: [IncomeTemplate]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(templates), forKey: key)
    }

    static func upsert(_ template: IncomeTemplate) {
        var list = all()
        if let i = list.firstIndex(where: { $0.id == template.id }) { list[i] = template } else { list.append(template) }
        save(list)
    }

    static func delete(id: UUID) {
        save(all().filter { $0.id != id })
    }
}
