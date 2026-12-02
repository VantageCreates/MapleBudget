import SwiftUI
import SwiftData

/// Monthly limits per category, and how much of each you've used.
struct BudgetView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \BudgetCategory.sortOrder) private var categories: [BudgetCategory]

    @State private var month = Date().startOfMonth
    @State private var editing: BudgetCategory?
    @State private var addingNew = false

    private var expenseCategories: [BudgetCategory] { categories.filter { !$0.isIncome } }
    private var incomeCategories: [BudgetCategory] { categories.filter(\.isIncome) }
    private var totalBudget: Double { expenseCategories.reduce(0) { $0 + $1.monthlyLimit } }
    private var totalSpent: Double { expenseCategories.reduce(0) { $0 + $1.total(in: month) } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    MonthSwitcher(month: $month)
                    LabeledContent("Budgeted") { AmountLabel(amount: totalBudget) }
                    LabeledContent("Spent") { AmountLabel(amount: totalSpent) }
                    LabeledContent("Remaining") {
                        AmountLabel(amount: totalBudget - totalSpent, font: .body.bold())
                            .foregroundStyle(totalBudget - totalSpent >= 0 ? Color.green : Color.red)
                    }
                }

                Section {
                    ForEach(expenseCategories) { category in
                        Button { editing = category } label: {
                            CategoryBudgetRow(category: category, spent: category.total(in: month))
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        for index in offsets { context.delete(expenseCategories[index]) }
                    }
                } header: {
                    Text("Spending categories")
                } footer: {
                    Text("Tip: cover needs first (rent, groceries, transit, phone), then pay yourself into savings, then wants.")
                }

                Section("Income categories") {
                    ForEach(incomeCategories) { category in
                        Button { editing = category } label: {
                            HStack(spacing: 12) {
                                IconBadge(systemName: category.icon, tint: .green)
                                Text(category.name)
                                Spacer()
                                AmountLabel(amount: category.total(in: month))
                                    .foregroundStyle(.green)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        for index in offsets { context.delete(incomeCategories[index]) }
                    }
                }
            }
            .navigationTitle("Budget")
            .toolbar {
                Button { addingNew = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Add category")
            }
            .sheet(item: $editing) { category in CategoryEditorView(category: category) }
            .sheet(isPresented: $addingNew) { CategoryEditorView(category: nil) }
        }
    }
}

struct CategoryBudgetRow: View {
    let category: BudgetCategory
    let spent: Double

    private var isOver: Bool { category.monthlyLimit > 0 && spent > category.monthlyLimit }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                IconBadge(systemName: category.icon)
                VStack(alignment: .leading, spacing: 2) {
                    Text(category.name)
                    if category.monthlyLimit > 0 {
                        Text(isOver
                             ? "\((spent - category.monthlyLimit).formatted(.currency(code: "CAD"))) over"
                             : "\((category.monthlyLimit - spent).formatted(.currency(code: "CAD"))) left")
                            .font(.caption)
                            .foregroundStyle(isOver ? Color.red : Color.secondary)
                    } else {
                        Text("No limit set").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    AmountLabel(amount: spent, font: .subheadline.weight(.semibold))
                    if category.monthlyLimit > 0 {
                        Text("of \(category.monthlyLimit.formatted(.currency(code: "CAD")))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if category.monthlyLimit > 0 {
                ProgressView(value: min(spent, category.monthlyLimit), total: category.monthlyLimit)
                    .tint(isOver ? .red : .accentColor)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

/// Add or edit a category: name, icon, and monthly limit.
struct CategoryEditorView: View {
    let category: BudgetCategory?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var name = ""
    @State private var icon = "cart.fill"
    @State private var limitText = ""
    @State private var isIncome = false
    @State private var didLoad = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                    if category == nil {
                        Toggle("This is an income category", isOn: $isIncome)
                    }
                }
                if !isIncome {
                    Section {
                        HStack {
                            Text("CAD").foregroundStyle(.secondary)
                            TextField("0.00", text: $limitText).keyboardType(.decimalPad)
                        }
                    } header: {
                        Text("Monthly limit")
                    } footer: {
                        Text("Leave empty for no limit.")
                    }
                }
                Section("Icon") {
                    IconPicker(selection: $icon)
                }
            }
            .navigationTitle(category == nil ? "New Category" : "Edit Category")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                guard !didLoad else { return }
                didLoad = true
                if let category {
                    name = category.name
                    icon = category.icon
                    limitText = AmountParser.text(for: category.monthlyLimit)
                    isIncome = category.isIncome
                }
            }
        }
    }

    private func save() {
        let limit = isIncome ? 0 : max(AmountParser.parse(limitText) ?? 0, 0)
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let category {
            category.name = trimmed
            category.icon = icon
            category.monthlyLimit = limit
        } else {
            let order = (try? context.fetchCount(FetchDescriptor<BudgetCategory>())) ?? 0
            context.insert(BudgetCategory(name: trimmed, icon: icon, monthlyLimit: limit, isIncome: isIncome, sortOrder: isIncome ? 100 + order : order))
        }
        dismiss()
    }
}
