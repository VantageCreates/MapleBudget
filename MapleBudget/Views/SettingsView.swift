import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage(SettingsKey.showHomeCurrency) private var showHome = false
    @AppStorage(SettingsKey.homeCurrencyCode) private var homeCode = "USD"
    @AppStorage(SettingsKey.cadToHomeRate) private var rate = 1.0

    private let currencyCodes = Locale.commonISOCurrencyCodes.filter { $0 != "CAD" }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Show my home currency", isOn: $showHome)
                    if showHome {
                        Picker("Home currency", selection: $homeCode) {
                            ForEach(currencyCodes, id: \.self) { code in
                                Text("\(code) – \(Locale.current.localizedString(forCurrencyCode: code) ?? code)").tag(code)
                            }
                        }
                        .pickerStyle(.navigationLink)
                        HStack {
                            Text("1 CAD =")
                            TextField("Rate", value: $rate, format: .number.precision(.fractionLength(0...4)))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                            Text(homeCode).foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Home currency")
                } footer: {
                    Text("Amounts are always saved in CAD. Your home currency is shown underneath to help you compare prices. Enter today's rate from your bank — the app never goes online to fetch rates.")
                }

                Section("Privacy") {
                    Label("Your data stays on this iPhone. No account, no bank login, no internet needed.", systemImage: "lock.shield.fill")
                        .font(.subheadline)
                }

                Section {
                    tip("creditcard.fill", "Build credit early", "A secured credit card that you pay in full every month helps you build a Canadian credit history.")
                    tip("doc.text.fill", "File taxes every year", "Even with little or no income, filing a return can make you eligible for benefits and credits.")
                    tip("chart.line.uptrend.xyaxis", "TFSA & RRSP", "Check your contribution room with the CRA before you contribute; going over the limit has penalties.")
                    tip("building.columns.fill", "Compare bank offers", "Many banks have newcomer packages. Watch for monthly fees once any promotion ends.")
                } header: {
                    Text("Newcomer money tips")
                } footer: {
                    Text("General information only, not financial advice.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func tip(_ icon: String, _ title: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).foregroundStyle(Color.accentColor).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold())
                Text(body).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
