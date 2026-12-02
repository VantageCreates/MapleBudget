import SwiftUI
import SwiftData

@main
struct MapleBudgetApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        // SwiftData stores everything privately on this device.
        .modelContainer(for: [MoneyEntry.self, BudgetCategory.self, SavingsGoal.self, SetupItem.self])
    }
}

struct ContentView: View {
    @Environment(\.modelContext) private var context

    var body: some View {
        TabView {
            Tab("Overview", systemImage: "chart.pie.fill") { OverviewView() }
            Tab("Activity", systemImage: "list.bullet.rectangle") { ActivityView() }
            Tab("Budget", systemImage: "chart.bar.fill") { BudgetView() }
            Tab("Settle In", systemImage: "checklist") { SettleInView() }
            Tab("Goals", systemImage: "target") { GoalsView() }
        }
        .onAppear { SeedData.seedIfNeeded(context) }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [MoneyEntry.self, BudgetCategory.self, SavingsGoal.self, SetupItem.self], inMemory: true)
}
