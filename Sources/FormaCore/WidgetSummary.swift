import Foundation

extension AppState {
  public func widgetSnapshot(on day: LocalDay) -> WidgetSnapshot? {
    guard onboarded else { return nil }
    let entries = entries(on: day)
    let totals = Nutrients.sum(entries.map(\.total))
    let goals = goals(on: day)
    return WidgetSnapshot(
      day: day.rawValue, energy: entries.isEmpty ? 0 : totals[.energy],
      energyPartial: totals.partial.contains(Nutrient.energy.rawValue),
      energyGoal: goals.energy,
      water: water.lazy.filter { $0.day == day }.reduce(0) { $0 + $1.ml },
      waterGoal: goals.water)
  }
}
