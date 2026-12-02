import SwiftUI
import SwiftData

/// The list of every income and expense, grouped by month.
struct ActivityView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \MoneyEntry.date, order: .reverse) private var entries: [MoneyEntry]

    @State private var showingAdd = false
    @State private var editing: MoneyEntry?
    @State private var search = ""

    private var filtered: [MoneyEntry] {
        guard !search.isEmpty else { return entries }
        return entries.filter {
            $0.note.localizedCaseInsensitiveContains(search)
                || ($0.category?.name.localizedCaseInsensitiveContains(search) ?? false)
        }
    }

    private var groupedByMonth: [(month: Date, items: [MoneyEntry])] {
        let groups = Dictionary(grouping: filtered) { $0.date.startOfMonth }
        return groups.keys.sorted(by: >).map { ($0, groups[$0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if entries.isEmpty {
                    ContentUnavailableView(
                        "No transactions yet",
                        systemImage: "tray",
                        description: Text("Tap + to add your first income or expense.")
                    )
                } else {
                    List {
                        ForEach(groupedByMonth, id: \.month) { group in
                            Section(group.month.formatted(.dateTime.month(.wide).year())) {
                                ForEach(group.items) { entry in
                                    Button { editing = entry } label: { EntryRow(entry: entry) }
                                        .buttonStyle(.plain)
                                }
                                .onDelete { offsets in
                                    for index in offsets { context.delete(group.items[index]) }
                                }
                            }
                        }
                    }
                    .searchable(text: $search, prompt: "Search notes or categories")
                }
            }
            .navigationTitle("Activity")
            .toolbar {
                Button { showingAdd = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Add transaction")
            }
            .sheet(isPresented: $showingAdd) { EntryEditorView(entry: nil) }
            .sheet(item: $editing) { entry in EntryEditorView(entry: entry) }
        }
    }
}

struct EntryRow: View {
    let entry: MoneyEntry

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(
                systemName: entry.category?.icon ?? (entry.isIncome ? "arrow.down.circle.fill" : "questionmark"),
                tint: entry.isIncome ? Color.green : Color.accentColor
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.category?.name ?? "Uncategorized")
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            AmountLabel(amount: entry.isIncome ? entry.amount : -entry.amount, font: .body.weight(.semibold))
                .foregroundStyle(entry.isIncome ? Color.green : Color.primary)
        }
        .contentShape(Rectangle())
    }

    private var subtitle: String {
        let date = entry.date.formatted(date: .abbreviated, time: .omitted)
        return entry.note.isEmpty ? date : "\(entry.note) · \(date)"
    }
}
