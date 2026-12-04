import FormaCore
import SwiftUI

enum Theme {
  static let lime = Color(red: 0.61, green: 0.97, blue: 0.42)
  static let ink = Color(red: 0.035, green: 0.05, blue: 0.07)
  static func color(_ n: Nutrient) -> Color {
    switch n {
    case .protein: .cyan
    case .carbs: .orange
    case .fat: .purple
    default: .green
    }
  }
}
func number(_ value: Double?, digits: Int = 1) -> String {
  guard let value else { return "—" }
  return value.formatted(.number.precision(.fractionLength(0...digits)))
}
extension FoodBasis { var label: String { self == .portion ? "porzioni" : rawValue } }
struct Card<Content: View>: View {
  @ViewBuilder var content: Content
  var body: some View {
    VStack(alignment: .leading, spacing: 16) { content }.padding(20).frame(
      maxWidth: .infinity, alignment: .leading
    ).background(
      Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24))
  }
}
struct PrimaryButton: View {
  var title: String
  var icon: String = "plus"
  var action: () -> Void
  var body: some View {
    Button(action: action) {
      Label(title, systemImage: icon).font(.headline).frame(maxWidth: .infinity).padding(
        .vertical, 15)
    }.buttonStyle(.plain).foregroundStyle(Theme.ink).background(
      Theme.lime, in: RoundedRectangle(cornerRadius: 16))
  }
}
struct MacroRow: View {
  var nutrients: Nutrients
  var goals: Goals
  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(alignment: .top, spacing: 14) { items }
      VStack(alignment: .leading, spacing: 16) { items }
    }
  }
  @ViewBuilder var items: some View {
    ForEach([Nutrient.protein, .carbs, .fat]) { n in
      VStack(alignment: .leading, spacing: 8) {
        Text(n.title).font(.caption).foregroundStyle(.secondary)
        Text("\(number(nutrients[n])) / \(number(goals.target(n))) g").font(
          .subheadline.weight(.semibold)
        ).monospacedDigit()
        ProgressView(
          value: min(nutrients[n] ?? 0, goals.target(n) ?? 1), total: goals.target(n) ?? 1
        ).tint(Theme.color(n))
        if nutrients.partial.contains(n.rawValue) {
          Text("Dati parziali").font(.caption2).foregroundStyle(.secondary)
        }
      }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
  }
}
struct NutrientRows: View {
  var nutrients: Nutrients
  var body: some View {
    ForEach(Nutrient.allCases) { n in
      HStack {
        Text(n.title)
        Spacer()
        Text("\(number(nutrients[n])) \(n.unit)\(nutrients.partial.contains(n.rawValue) ? " *":"")")
          .foregroundStyle(nutrients[n] == nil ? .secondary : .primary).monospacedDigit()
      }
    }
  }
}
struct DayPicker: View {
  @Environment(Store.self) private var store
  var body: some View {
    VStack(spacing: 0) {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 0) {
          earlier
          calendarPicker
          later
        }
        VStack(spacing: 0) {
          calendarPicker
          HStack(spacing: 0) {
            earlier
            Spacer(minLength: 0)
            later
          }
        }
      }
      if !Calendar.current.isDateInToday(store.date) {
        Button {
          store.date = .now
        } label: {
          Text("Torna a oggi").font(.subheadline.weight(.medium)).frame(minHeight: 44)
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier("day-today")
      }
    }.frame(maxWidth: .infinity)
  }

  private var calendarPicker: some View {
    @Bindable var store = store
    return DatePicker("Giorno", selection: $store.date, displayedComponents: .date)
      .datePickerStyle(.compact)
      .labelsHidden()
      .fixedSize(horizontal: true, vertical: false)
      .accessibilityIdentifier("day-date")
  }

  @ViewBuilder private var earlier: some View {
    arrow(-7, icon: "chevron.backward.2", label: "Indietro di 7 giorni", id: "day-back-week")
    arrow(-1, icon: "chevron.backward", label: "Giorno precedente", id: "day-back-one")
  }

  @ViewBuilder private var later: some View {
    arrow(1, icon: "chevron.forward", label: "Giorno successivo", id: "day-forward-one")
    arrow(7, icon: "chevron.forward.2", label: "Avanti di 7 giorni", id: "day-forward-week")
  }

  private func arrow(_ days: Int, icon: String, label: String, id: String) -> some View {
    Button {
      if let date = Calendar.current.date(byAdding: .day, value: days, to: store.date) {
        store.date = date
      }
    } label: {
      HStack(spacing: 2) {
        if days == 7 { Text("7").font(.caption.bold()) }
        Image(systemName: icon)
        if days == -7 { Text("7").font(.caption.bold()) }
      }.font(.subheadline.weight(.semibold))
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(Rectangle())
    }
    .buttonStyle(.borderless)
    .accessibilityLabel(Text(label))
    .accessibilityIdentifier(id)
  }
}
struct EmptyHint: View {
  var title: String
  var detail: String
  var icon: String
  var body: some View {
    ContentUnavailableView(title, systemImage: icon, description: Text(detail)).padding(
      .vertical, 12)
  }
}
