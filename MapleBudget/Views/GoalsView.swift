import SwiftUI
import SwiftData

struct GoalsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \SavingsGoal.createdAt) private var goals: [SavingsGoal]
    @State private var addingNew = false

    var body: some View {
        NavigationStack {
            Group {
                if goals.isEmpty {
                    ContentUnavailableView(
                        "No savings goals",
                        systemImage: "target",
                        description: Text("Tap + to start saving for an emergency fund, a TFSA, a car, or a trip home.")
                    )
                } else {
                    List {
                        ForEach(goals) { goal in
                            NavigationLink {
                                GoalDetailView(goal: goal)
                            } label: {
                                GoalRow(goal: goal)
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets { context.delete(goals[index]) }
                        }
                    }
                }
            }
            .navigationTitle("Goals")
            .toolbar {
                Button { addingNew = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Add goal")
            }
            .sheet(isPresented: $addingNew) { NewGoalView() }
        }
    }
}

struct GoalRow: View {
    let goal: SavingsGoal

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                IconBadge(systemName: goal.icon, tint: .green)
                VStack(alignment: .leading, spacing: 2) {
                    Text(goal.name).font(.headline)
                    Text("\(goal.savedAmount.formatted(.currency(code: "CAD"))) of \(goal.targetAmount.formatted(.currency(code: "CAD")))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(Int(goal.progress * 100))%").font(.headline).foregroundStyle(.green)
            }
            ProgressView(value: goal.progress).tint(.green)
            if let monthly = goal.monthlyNeeded, let deadline = goal.deadline {
                Text("Save \(monthly.formatted(.currency(code: "CAD")))/month to reach it by \(deadline.formatted(.dateTime.month(.abbreviated).year()))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if goal.remaining == 0 {
                Text("Goal reached!").font(.caption.bold()).foregroundStyle(.green)
            }
        }
        .padding(.vertical, 4)
    }
}

struct GoalDetailView: View {
    @Bindable var goal: SavingsGoal

    @State private var showingContribution = false
    @State private var isWithdrawal = false
    @State private var amountText = ""

    var body: some View {
        Form {
            Section {
                VStack(spacing: 12) {
                    ZStack {
                        Circle().stroke(Color.green.opacity(0.15), lineWidth: 16)
                        Circle()
                            .trim(from: 0, to: goal.progress)
                            .stroke(Color.green, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.easeInOut, value: goal.progress)
                        VStack {
                            Text("\(Int(goal.progress * 100))%").font(.largeTitle.bold())
                            AmountLabel(amount: goal.savedAmount, alignment: .center)
                        }
                    }
                    .frame(width: 180, height: 180)
                    .padding(.top, 8)

                    HStack {
                        Button {
                            isWithdrawal = false
                            amountText = ""
                            showingContribution = true
                        } label: {
                            Label("Add money", systemImage: "plus.circle.fill").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.green)

                        Button {
                            isWithdrawal = true
                            amountText = ""
                            showingContribution = true
                        } label: {
                            Label("Take out", systemImage: "minus.circle").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .listRowBackground(Color.clear)

            Section("Goal") {
                TextField("Name", text: $goal.name)
                LabeledContent("Target (CAD)") {
                    TextField("Target", value: $goal.targetAmount, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                LabeledContent("Remaining") { AmountLabel(amount: goal.remaining) }
                Toggle("Target date", isOn: Binding(
                    get: { goal.deadline != nil },
                    set: { goal.deadline = $0 ? Calendar.current.date(byAdding: .year, value: 1, to: .now) : nil }
                ))
                if goal.deadline != nil {
                    DatePicker("Reach by", selection: Binding(
                        get: { goal.deadline ?? .now },
                        set: { goal.deadline = $0 }
                    ), in: Date.now..., displayedComponents: .date)
                }
                if let monthly = goal.monthlyNeeded {
                    LabeledContent("Save per month") { AmountLabel(amount: monthly, font: .body.bold()) }
                }
            }

            Section("Icon") {
                IconPicker(selection: $goal.icon)
            }
        }
        .navigationTitle(goal.name)
        .navigationBarTitleDisplayMode(.inline)
        .alert(isWithdrawal ? "Take money out" : "Add to \(goal.name)", isPresented: $showingContribution) {
            TextField("Amount in CAD", text: $amountText)
                .keyboardType(.decimalPad)
            Button(isWithdrawal ? "Take out" : "Add") {
                guard let value = AmountParser.parse(amountText), value > 0 else { return }
                goal.savedAmount = isWithdrawal ? max(goal.savedAmount - value, 0) : goal.savedAmount + value
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}

struct NewGoalView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var name = ""
    @State private var icon = "target"
    @State private var targetText = ""
    @State private var hasDeadline = true
    @State private var deadline = Calendar.current.date(byAdding: .year, value: 1, to: .now) ?? .now

    private let templates: [(name: String, icon: String, note: String)] = [
        ("Emergency Fund", "shield.lefthalf.filled", "3–6 months of essential expenses"),
        ("TFSA Contribution", "chart.line.uptrend.xyaxis", "Tax-Free Savings Account"),
        ("RRSP Contribution", "building.columns.fill", "Retirement savings, reduces taxable income"),
        ("Car", "car.fill", "Down payment or purchase"),
        ("Trip Home", "airplane", "Visit family"),
        ("Course or Credential", "graduationcap.fill", "Get your credentials recognised"),
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Start from an idea") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(templates, id: \.name) { template in
                                Button {
                                    name = template.name
                                    icon = template.icon
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Image(systemName: template.icon).font(.title3)
                                        Text(template.name).font(.subheadline.bold())
                                        Text(template.note).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                                    }
                                    .frame(width: 130, height: 90, alignment: .topLeading)
                                    .padding(10)
                                    .background(
                                        name == template.name ? Color.accentColor.opacity(0.18) : Color(.tertiarySystemFill),
                                        in: RoundedRectangle(cornerRadius: 12)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                Section("Details") {
                    TextField("Goal name", text: $name)
                    HStack {
                        Text("Target")
                        Spacer()
                        Text("CAD").foregroundStyle(.secondary)
                        TextField("0.00", text: $targetText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 140)
                    }
                    Toggle("Target date", isOn: $hasDeadline)
                    if hasDeadline {
                        DatePicker("Reach by", selection: $deadline, in: Date.now..., displayedComponents: .date)
                    }
                }
                Section("Icon") {
                    IconPicker(selection: $icon)
                }
            }
            .navigationTitle("New Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        context.insert(SavingsGoal(
                            name: name.trimmingCharacters(in: .whitespaces),
                            icon: icon,
                            targetAmount: AmountParser.parse(targetText) ?? 0,
                            deadline: hasDeadline ? deadline : nil
                        ))
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || (AmountParser.parse(targetText) ?? 0) <= 0)
                }
            }
        }
    }
}
