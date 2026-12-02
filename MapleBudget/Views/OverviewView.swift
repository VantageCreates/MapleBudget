import SwiftUI
import SwiftData
import Charts

struct OverviewView: View {
    @Query(sort: \MoneyEntry.date, order: .reverse) private var entries: [MoneyEntry]
    @Query(sort: \BudgetCategory.sortOrder) private var categories: [BudgetCategory]
    @Query(sort: \SetupItem.sortOrder) private var setupItems: [SetupItem]
    @Query(sort: \SavingsGoal.createdAt) private var goals: [SavingsGoal]

    @State private var month = Date().startOfMonth
    @State private var showingAdd = false
    @State private var showingSettings = false

    private struct Slice: Identifiable {
        let name: String
        let amount: Double
        var id: String { name }
    }

    private var monthEntries: [MoneyEntry] {
        entries.filter { $0.date >= month && $0.date < month.endOfMonth }
    }
    private var income: Double { monthEntries.filter(\.isIncome).reduce(0) { $0 + $1.amount } }
    private var spent: Double { monthEntries.filter { !$0.isIncome }.reduce(0) { $0 + $1.amount } }
    private var budgetTotal: Double { categories.filter { !$0.isIncome }.reduce(0) { $0 + $1.monthlyLimit } }

    private var slices: [Slice] {
        Dictionary(grouping: monthEntries.filter { !$0.isIncome }) { $0.category?.name ?? "Uncategorized" }
            .map { Slice(name: $0.key, amount: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.amount > $1.amount }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    MonthSwitcher(month: $month)
                        .card()

                    HStack(spacing: 12) {
                        stat("Income", income, .green)
                        stat("Spent", spent, .red)
                    }
                    stat("Left this month", income - spent, income - spent >= 0 ? .blue : .orange)

                    budgetCard
                    spendingCard
                    settleInCard
                    goalsCard
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Overview")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Settings")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingAdd = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Add transaction")
                }
            }
            .sheet(isPresented: $showingAdd) { EntryEditorView(entry: nil) }
            .sheet(isPresented: $showingSettings) { SettingsView() }
        }
    }

    private func stat(_ title: String, _ amount: Double, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            AmountLabel(amount: amount, font: .title2.bold(), alignment: .leading)
                .foregroundStyle(tint)
        }
        .card()
    }

    private var budgetCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Monthly budget").font(.headline)
            if budgetTotal > 0 {
                ProgressView(value: min(spent, budgetTotal), total: budgetTotal)
                    .tint(spent > budgetTotal ? .red : .accentColor)
                HStack {
                    Text("\(spent.formatted(.currency(code: "CAD"))) of \(budgetTotal.formatted(.currency(code: "CAD")))")
                    Spacer()
                    Text(spent > budgetTotal ? "Over budget" : "\(Int((spent / budgetTotal) * 100))% used")
                        .foregroundStyle(spent > budgetTotal ? .red : .secondary)
                }
                .font(.subheadline)
            } else {
                Text("Set monthly limits in the Budget tab.").foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private var spendingCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Where your money went").font(.headline)
            if slices.isEmpty {
                Text("No expenses this month yet. Tap + to add one.")
                    .foregroundStyle(.secondary)
            } else {
                Chart(slices) { slice in
                    SectorMark(angle: .value("Amount", slice.amount), innerRadius: .ratio(0.6), angularInset: 1.5)
                        .foregroundStyle(by: .value("Category", slice.name))
                        .cornerRadius(4)
                }
                .frame(height: 220)
                ForEach(slices.prefix(5)) { slice in
                    HStack {
                        Text(slice.name)
                        Spacer()
                        AmountLabel(amount: slice.amount)
                    }
                    .font(.subheadline)
                }
            }
        }
        .card()
    }

    private var settleInCard: some View {
        let done = setupItems.filter(\.isDone).count
        let remainingCost = setupItems.filter { !$0.isDone }.reduce(0) { $0 + $1.estimatedCost }
        return VStack(alignment: .leading, spacing: 10) {
            Label("Settling in", systemImage: "checklist").font(.headline)
            ProgressView(value: Double(done), total: Double(max(setupItems.count, 1)))
            HStack {
                Text("\(done) of \(setupItems.count) steps done")
                Spacer()
                VStack(alignment: .trailing) {
                    Text("Still to budget").font(.caption).foregroundStyle(.secondary)
                    AmountLabel(amount: remainingCost, font: .subheadline.bold())
                }
            }
            .font(.subheadline)
        }
        .card()
    }

    private var goalsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Savings goals", systemImage: "target").font(.headline)
            if goals.isEmpty {
                Text("Add a goal in the Goals tab.").foregroundStyle(.secondary)
            }
            ForEach(goals.prefix(3)) { goal in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(goal.name)
                        Spacer()
                        Text("\(Int(goal.progress * 100))%").foregroundStyle(.secondary)
                    }
                    .font(.subheadline)
                    ProgressView(value: goal.progress).tint(.green)
                }
            }
        }
        .card()
    }
}
