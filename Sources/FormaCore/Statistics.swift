import Foundation

public struct TrendPoint: Identifiable, Sendable, Equatable {
  public var date: Date
  public var value: Double
  public var id: Date { date }
  public init(date: Date, value: Double) {
    self.date = date
    self.value = value
  }
}
public enum Statistics {
  public static func dailyEnergy(
    state: AppState, end: Date, days: Int, timeZone: TimeZone = .current
  ) -> [TrendPoint] {
    guard days > 0 else { return [] }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let last = calendar.startOfDay(for: end)
    guard let first = calendar.date(byAdding: .day, value: 1 - days, to: last) else { return [] }
    let firstDay = LocalDay(first, timeZone: timeZone)
    let lastDay = LocalDay(last, timeZone: timeZone)
    var energy: [LocalDay: Double] = [:]
    for entry in state.entries where entry.day >= firstDay && entry.day <= lastDay {
      if let value = entry.total[.energy] { energy[entry.day, default: 0] += value }
    }
    return (0..<days).compactMap { offset in
      guard let date = calendar.date(byAdding: .day, value: offset, to: first),
        let value = energy[LocalDay(date, timeZone: timeZone)]
      else { return nil }
      return TrendPoint(date: calendar.startOfDay(for: date), value: value)
    }
  }
  public static func dailyWeight(_ records: [BodyEntry], timeZone: TimeZone = .current)
    -> [TrendPoint]
  {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let groups = Dictionary(grouping: records) { calendar.startOfDay(for: $0.date) }
    return groups.map { date, items in
      TrendPoint(date: date, value: items.reduce(0) { $0 + $1.kg } / Double(items.count))
    }.sorted { $0.date < $1.date }
  }
  /// Equal weight per measured day. No interpolation or filling absent days.
  public static func rollingWeight(
    _ records: [BodyEntry], window: Int = 7, timeZone: TimeZone = .current
  ) -> [TrendPoint] {
    guard window > 0 else { return [] }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    return rollingWeight(
      daily: dailyWeight(records, timeZone: timeZone), window: window, calendar: calendar)
  }
  /// Input is the chronological output of dailyWeight.
  public static func rollingWeight(
    daily: [TrendPoint], window: Int = 7, calendar: Calendar = .current
  ) -> [TrendPoint] {
    guard window > 0 else { return [] }
    var left = 0
    var sum = 0.0
    return daily.enumerated().map { right, point in
      let from = calendar.date(byAdding: .day, value: -(window - 1), to: point.date)!
      while left < right && daily[left].date < from {
        sum -= daily[left].value
        left += 1
      }
      if left == right { sum = 0 }
      sum += point.value
      return TrendPoint(date: point.date, value: sum / Double(right - left + 1))
    }
  }
}
