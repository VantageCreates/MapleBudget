import Foundation
import SwiftData

/// Fills the app with sensible starting categories and a newcomer checklist the first time it runs.
/// All amounts are rough starting points in CAD — edit them to match your city and situation.
enum SeedData {
    static func seedIfNeeded(_ context: ModelContext) {
        let existing = (try? context.fetchCount(FetchDescriptor<BudgetCategory>())) ?? 0
        guard existing == 0 else { return }

        let expenseCategories: [(String, String, Double)] = [
            ("Rent & Utilities", "house.fill", 1600),
            ("Groceries", "cart.fill", 400),
            ("Transit", "bus.fill", 150),
            ("Phone & Internet", "wifi", 100),
            ("Dining Out", "fork.knife", 100),
            ("Clothing & Winter Gear", "snowflake", 75),
            ("Health", "cross.case.fill", 50),
            ("Money Sent Home", "paperplane.fill", 0),
            ("Fun & Personal", "sparkles", 75),
            ("Other", "ellipsis.circle.fill", 100),
        ]
        for (index, item) in expenseCategories.enumerated() {
            context.insert(BudgetCategory(name: item.0, icon: item.1, monthlyLimit: item.2, sortOrder: index))
        }

        let incomeCategories: [(String, String)] = [
            ("Salary", "briefcase.fill"),
            ("Side Work", "hammer.fill"),
            ("Benefits & Refunds", "building.columns.fill"),
            ("Other Income", "plus.circle.fill"),
        ]
        for (index, item) in incomeCategories.enumerated() {
            context.insert(BudgetCategory(name: item.0, icon: item.1, isIncome: true, sortOrder: 100 + index))
        }

        let checklist: [(String, String, String, Double)] = [
            ("First week", "Apply for your SIN", "Social Insurance Number from Service Canada. You need it to work and to file taxes. Free.", 0),
            ("First week", "Get a Canadian phone plan / SIM", "Prepaid plans are an easy start while you build credit.", 50),
            ("First week", "Open a bank account", "Ask about newcomer packages — many waive fees for a while.", 0),
            ("First week", "Transit pass or card", "Monthly passes are usually cheaper than paying per ride.", 150),
            ("First week", "First groceries & kitchen basics", "Pots, dishes, staples.", 300),
            ("First month", "Apply for provincial health card", "Some provinces have a waiting period before coverage starts.", 0),
            ("First month", "Private health insurance (if there is a waiting period)", "Covers you until provincial coverage begins.", 100),
            ("First month", "Rent deposit (first + last month)", "Common in many provinces. Get a receipt and a written lease.", 3200),
            ("First month", "Basic furniture & bedding", "Check second-hand marketplaces to save money.", 600),
            ("First month", "Tenant insurance", "Often required by landlords; usually low-cost per month.", 25),
            ("First few months", "Winter coat, boots, gloves, hat", "Buy before the first cold snap — end-of-season sales help.", 400),
            ("First few months", "Secured credit card to build credit", "Pay it in full every month to build a credit history.", 0),
            ("First few months", "Driver's licence exchange or test", "Rules depend on your province and home country.", 100),
            ("First few months", "Emergency fund started", "Aim for at least one month of expenses to begin with.", 0),
        ]
        for (index, item) in checklist.enumerated() {
            context.insert(SetupItem(title: item.1, detail: item.2, stage: item.0, estimatedCost: item.3, sortOrder: index))
        }

        context.insert(SavingsGoal(
            name: "Emergency Fund",
            icon: "shield.lefthalf.filled",
            targetAmount: 5000,
            deadline: Calendar.current.date(byAdding: .month, value: 12, to: .now)
        ))

        try? context.save()
    }
}
