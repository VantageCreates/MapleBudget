import SwiftUI
import SwiftData

/// Add a new transaction (entry == nil) or edit an existing one.
struct EntryEditorView: View {
    let entry: MoneyEntry?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \BudgetCategory.sortOrder) private var categories: [BudgetCategory]

    @AppStorage(SettingsKey.showHomeCurrency) private var showHome = false
    @AppStorage(SettingsKey.homeCurrencyCode) private var homeCode = "USD"
    @AppStorage(SettingsKey.cadToHomeRate) private var rate = 1.0

    @State private var isIncome = false
    @State private var amountText = ""
    @State private var enteredInHomeCurrency = false
    @State private var category: BudgetCategory?
    @State private var date = Date()
    @State private var note = ""
    @State private var didLoad = false

    private var canUseHomeCurrency: Bool { showHome && homeCode != "CAD" && rate > 0 }
    private var typedAmount: Double? { AmountParser.parse(amountText) }

    /// The amount converted to CAD (the app stores everything in CAD).
    private var amountInCAD: Double? {
        guard let typedAmount, typedAmount > 0 else { return nil }
        return (enteredInHomeCurrency && canUseHomeCurrency) ? typedAmount / rate : typedAmount
    }

    private var matchingCategories: [BudgetCategory] {
        categories.filter { $0.isIncome == isIncome }
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Type", selection: $isIncome) {
                    Text("Expense").tag(false)
                    Text("Income").tag(true)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)

                Section("Amount") {
                    HStack {
                        Text(enteredInHomeCurrency && canUseHomeCurrency ? homeCode : "CAD")
                            .foregroundStyle(.secondary)
                        TextField("0.00", text: $amountText)
                            .keyboardType(.decimalPad)
                            .font(.title2.weight(.semibold))
                    }
                    if canUseHomeCurrency {
                        Toggle("I paid in \(homeCode)", isOn: $enteredInHomeCurrency)
                        if enteredInHomeCurrency, let amountInCAD {
                            LabeledContent("Saved as", value: amountInCAD.formatted(.currency(code: "CAD")))
                        }
                    }
                }

                Section("Details") {
                    Picker("Category", selection: $category) {
                        Text("None").tag(BudgetCategory?.none)
                        ForEach(matchingCategories) { item in
                            Label(item.name, systemImage: item.icon).tag(Optional(item))
                        }
                    }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Note (optional)", text: $note)
                }
            }
            .navigationTitle(entry == nil ? "New \(isIncome ? "Income" : "Expense")" : "Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(amountInCAD == nil)
                }
            }
            .onChange(of: isIncome) {
                if category?.isIncome != isIncome { category = nil }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        guard let entry else { return }
        isIncome = entry.isIncome
        amountText = AmountParser.text(for: entry.amount)
        category = entry.category
        date = entry.date
        note = entry.note
    }

    private func save() {
        guard let amountInCAD else { return }
        let trimmedNote = note.trimmingCharacters(in: .whitespaces)
        if let entry {
            entry.amount = amountInCAD
            entry.isIncome = isIncome
            entry.category = category
            entry.date = date
            entry.note = trimmedNote
        } else {
            context.insert(MoneyEntry(amount: amountInCAD, date: date, note: trimmedNote, isIncome: isIncome, category: category))
        }
        dismiss()
    }
}
