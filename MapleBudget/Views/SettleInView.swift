import SwiftUI
import SwiftData

/// A checklist of one-time costs and tasks for your first months in Canada.
struct SettleInView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \SetupItem.sortOrder) private var items: [SetupItem]

    @State private var editing: SetupItem?
    @State private var addingNew = false

    private var doneCount: Int { items.filter(\.isDone).count }
    private var totalEstimate: Double { items.reduce(0) { $0 + $1.estimatedCost } }
    private var remainingEstimate: Double { items.filter { !$0.isDone }.reduce(0) { $0 + $1.estimatedCost } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        ProgressView(value: Double(doneCount), total: Double(max(items.count, 1))) {
                            Text("\(doneCount) of \(items.count) done").font(.headline)
                        }
                        LabeledContent("Total setup estimate") { AmountLabel(amount: totalEstimate) }
                        LabeledContent("Still to pay for") {
                            AmountLabel(amount: remainingEstimate, font: .body.bold())
                        }
                    }
                    .padding(.vertical, 4)
                } footer: {
                    Text("Costs are rough starting estimates in CAD. Tap any item to change it for your city.")
                }

                ForEach(SetupItem.stages, id: \.self) { stage in
                    let stageItems = items.filter { $0.stage == stage }
                    if !stageItems.isEmpty {
                        Section(stage) {
                            ForEach(stageItems) { item in
                                SetupRow(item: item) { editing = item }
                            }
                            .onDelete { offsets in
                                for index in offsets { context.delete(stageItems[index]) }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Settle In")
            .toolbar {
                Button { addingNew = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Add checklist item")
            }
            .sheet(item: $editing) { item in SetupItemEditorView(item: item) }
            .sheet(isPresented: $addingNew) { SetupItemEditorView(item: nil) }
        }
    }
}

struct SetupRow: View {
    @Bindable var item: SetupItem
    let onEdit: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button {
                withAnimation { item.isDone.toggle() }
            } label: {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(item.isDone ? Color.green : Color.secondary)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(item.isDone ? "Mark not done" : "Mark done")

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .strikethrough(item.isDone)
                    .foregroundStyle(item.isDone ? Color.secondary : Color.primary)
                if !item.detail.isEmpty {
                    Text(item.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if item.estimatedCost > 0 {
                AmountLabel(amount: item.estimatedCost, font: .subheadline)
                    .foregroundStyle(item.isDone ? Color.secondary : Color.primary)
            } else {
                Text("Free").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onEdit)
    }
}

struct SetupItemEditorView: View {
    let item: SetupItem?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var title = ""
    @State private var detail = ""
    @State private var stage = SetupItem.stages[0]
    @State private var costText = ""
    @State private var isDone = false
    @State private var didLoad = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What needs doing?", text: $title)
                    TextField("Notes", text: $detail, axis: .vertical)
                        .lineLimit(2...5)
                }
                Section {
                    Picker("When", selection: $stage) {
                        ForEach(SetupItem.stages, id: \.self) { Text($0) }
                    }
                    HStack {
                        Text("Estimated cost")
                        Spacer()
                        Text("CAD").foregroundStyle(.secondary)
                        TextField("0.00", text: $costText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 120)
                    }
                    Toggle("Done", isOn: $isDone)
                }
            }
            .navigationTitle(item == nil ? "New Item" : "Edit Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                guard !didLoad else { return }
                didLoad = true
                if let item {
                    title = item.title
                    detail = item.detail
                    stage = item.stage
                    costText = AmountParser.text(for: item.estimatedCost)
                    isDone = item.isDone
                }
            }
        }
    }

    private func save() {
        let cost = max(AmountParser.parse(costText) ?? 0, 0)
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        if let item {
            item.title = trimmed
            item.detail = detail
            item.stage = stage
            item.estimatedCost = cost
            item.isDone = isDone
        } else {
            let order = (try? context.fetchCount(FetchDescriptor<SetupItem>())) ?? 0
            context.insert(SetupItem(title: trimmed, detail: detail, stage: stage, estimatedCost: cost, isDone: isDone, sortOrder: order))
        }
        dismiss()
    }
}
