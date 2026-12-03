import Foundation

/// A fresh device seeds the default jars before iCloud has delivered the
/// real ones, so after the first sync every default jar shows up twice:
/// the real one with history and an empty copy. This picks the empty
/// copies that are safe to drop.
///
/// A jar goes only when it is completely empty (no operations, no goal,
/// not used by settings or a monthly payment) AND another jar with the
/// same name already has operations. Two empty twins are both kept: one of
/// them may be a real jar whose history hasn't synced yet, and deleting
/// it would propagate to every device.
enum SeedDuplicates {
    struct Jar {
        let id: UUID
        let name: String
        let transactionCount: Int
        let hasGoal: Bool
    }

    static func idsToDelete(_ jars: [Jar], referenced: Set<UUID>) -> [UUID] {
        let groups = Dictionary(grouping: jars) {
            $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }
        return groups.values.flatMap { group -> [UUID] in
            guard group.count > 1, group.contains(where: { $0.transactionCount > 0 }) else { return [] }
            return group
                .filter { $0.transactionCount == 0 && !$0.hasGoal && !referenced.contains($0.id) }
                .map(\.id)
        }
    }
}
