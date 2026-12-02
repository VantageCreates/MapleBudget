import Foundation
import SwiftData

/// A single income or expense. All amounts are stored in Canadian dollars (CAD).
@Model
final class MoneyEntry {
    var amount: Double
    var date: Date
    var note: String
    var isIncome: Bool
    var category: BudgetCategory?

    init(amount: Double, date: Date = .now, note: String = "", isIncome: Bool, category: BudgetCategory? = nil) {
        self.amount = amount
        self.date = date
        self.note = note
        self.isIncome = isIncome
        self.category = category
    }
}

/// A spending or income category, with an optional monthly budget limit.
@Model
final class BudgetCategory {
    var name: String
    var icon: String          // SF Symbol name
    var monthlyLimit: Double  // 0 means "no limit set"
    var isIncome: Bool
    var sortOrder: Int

    @Relationship(deleteRule: .nullify, inverse: \MoneyEntry.category)
    var entries: [MoneyEntry] = []

    init(name: String, icon: String, monthlyLimit: Double = 0, isIncome: Bool = false, sortOrder: Int = 0) {
        self.name = name
        self.icon = icon
        self.monthlyLimit = monthlyLimit
        self.isIncome = isIncome
        self.sortOrder = sortOrder
    }

    /// Total spent (or earned) in this category during the month that starts at `month`.
    func total(in month: Date) -> Double {
        entries
            .filter { $0.date >= month && $0.date < month.endOfMonth }
            .reduce(0) { $0 + $1.amount }
    }
}

/// Something to save up for: an emergency fund, a TFSA contribution, a car...
@Model
final class SavingsGoal {
    var name: String
    var icon: String
    var targetAmount: Double
    var savedAmount: Double
    var deadline: Date?
    var createdAt: Date

    init(name: String, icon: String, targetAmount: Double, savedAmount: Double = 0, deadline: Date? = nil) {
        self.name = name
        self.icon = icon
        self.targetAmount = targetAmount
        self.savedAmount = savedAmount
        self.deadline = deadline
        self.createdAt = .now
    }

    var progress: Double {
        guard targetAmount > 0 else { return 0 }
        return min(savedAmount / targetAmount, 1)
    }

    var remaining: Double { max(targetAmount - savedAmount, 0) }

    /// How much to save each month to hit the deadline (nil if no deadline).
    var monthlyNeeded: Double? {
        guard let deadline, remaining > 0 else { return nil }
        // Compare whole days so a goal set "12 months from now" counts as 12 months, not 11.
        let calendar = Calendar.current
        let months = calendar.dateComponents(
            [.month],
            from: calendar.startOfDay(for: .now),
            to: calendar.startOfDay(for: deadline)
        ).month ?? 0
        return remaining / Double(max(months, 1))
    }
}

/// One step of settling in to Canada (SIN, bank account, rent deposit, winter gear...).
@Model
final class SetupItem {
    var title: String
    var detail: String
    var stage: String          // "First week", "First month", "First few months"
    var estimatedCost: Double
    var isDone: Bool
    var sortOrder: Int

    init(title: String, detail: String = "", stage: String, estimatedCost: Double = 0, isDone: Bool = false, sortOrder: Int = 0) {
        self.title = title
        self.detail = detail
        self.stage = stage
        self.estimatedCost = estimatedCost
        self.isDone = isDone
        self.sortOrder = sortOrder
    }

    static let stages = ["First week", "First month", "First few months"]
}
