import SwiftUI

// MARK: - Dates

extension Date {
    var startOfMonth: Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: self)) ?? self
    }

    var endOfMonth: Date {
        Calendar.current.date(byAdding: .month, value: 1, to: startOfMonth) ?? self
    }
}

// MARK: - Settings keys (stored with @AppStorage, on this device only)

enum SettingsKey {
    static let showHomeCurrency = "showHomeCurrency"
    static let homeCurrencyCode = "homeCurrencyCode"
    static let cadToHomeRate = "cadToHomeRate"
}

// MARK: - Parsing typed amounts

enum AmountParser {
    /// Turns text like "1,250.50" or "1250,5" into a number.
    static func parse(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = .current
        if let number = formatter.number(from: trimmed) { return number.doubleValue }
        return Double(trimmed.replacingOccurrences(of: ",", with: ""))
    }

    static func text(for value: Double) -> String {
        value == 0 ? "" : String(format: "%.2f", value)
    }
}

// MARK: - Shared UI pieces

/// Shows an amount in CAD and, if turned on in Settings, the same amount in your home currency.
struct AmountLabel: View {
    let amount: Double
    var font: Font = .body
    var alignment: HorizontalAlignment = .trailing

    @AppStorage(SettingsKey.showHomeCurrency) private var showHome = false
    @AppStorage(SettingsKey.homeCurrencyCode) private var homeCode = "USD"
    @AppStorage(SettingsKey.cadToHomeRate) private var rate = 1.0

    var body: some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(amount, format: .currency(code: "CAD"))
                .font(font)
                .monospacedDigit()
            if showHome && homeCode != "CAD" && rate > 0 {
                Text(amount * rate, format: .currency(code: homeCode))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }
}

/// Left/right arrows to move between months.
struct MonthSwitcher: View {
    @Binding var month: Date

    var body: some View {
        HStack {
            Button { shift(-1) } label: {
                Image(systemName: "chevron.left").padding(8)
            }
            .accessibilityLabel("Previous month")
            Spacer()
            Text(month.formatted(.dateTime.month(.wide).year()))
                .font(.headline)
            Spacer()
            Button { shift(1) } label: {
                Image(systemName: "chevron.right").padding(8)
            }
            .accessibilityLabel("Next month")
            .disabled(month >= Date().startOfMonth)
        }
        .buttonStyle(.borderless)
    }

    private func shift(_ months: Int) {
        if let newMonth = Calendar.current.date(byAdding: .month, value: months, to: month) {
            month = newMonth.startOfMonth
        }
    }
}

struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

extension View {
    func card() -> some View { modifier(CardStyle()) }
}

/// A round coloured icon used in rows.
struct IconBadge: View {
    let systemName: String
    var tint: Color = .accentColor

    var body: some View {
        Image(systemName: systemName)
            .font(.body.weight(.semibold))
            .foregroundStyle(tint)
            .frame(width: 38, height: 38)
            .background(tint.opacity(0.15), in: Circle())
    }
}

/// SF Symbols offered when choosing an icon for a category or goal.
enum IconChoices {
    static let all = [
        "house.fill", "cart.fill", "bus.fill", "car.fill", "wifi", "phone.fill",
        "fork.knife", "cup.and.saucer.fill", "snowflake", "tshirt.fill", "cross.case.fill", "pills.fill",
        "paperplane.fill", "gift.fill", "sparkles", "gamecontroller.fill", "book.fill", "graduationcap.fill",
        "figure.2.and.child.holdinghands", "pawprint.fill", "airplane", "bolt.fill", "dumbbell.fill", "ellipsis.circle.fill",
        "briefcase.fill", "hammer.fill", "building.columns.fill", "plus.circle.fill", "banknote.fill", "creditcard.fill",
        "shield.lefthalf.filled", "chart.line.uptrend.xyaxis", "leaf.fill", "heart.fill", "star.fill", "target",
    ]
}

struct IconPicker: View {
    @Binding var selection: String

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
            ForEach(IconChoices.all, id: \.self) { icon in
                Button {
                    selection = icon
                } label: {
                    Image(systemName: icon)
                        .frame(width: 40, height: 40)
                        .foregroundStyle(selection == icon ? Color.white : Color.accentColor)
                        .background(selection == icon ? Color.accentColor : Color.accentColor.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(icon)
            }
        }
        .padding(.vertical, 4)
    }
}
