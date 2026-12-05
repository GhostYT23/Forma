import Foundation

/// Only these daily aggregates cross the app group boundary.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
  public static let kind = "FormaToday"
  public static let appGroup = "group.it.giacomo.Forma"
  public static let filename = "today-widget-v1.json"

  public var day: String
  public var energy: Double?
  public var energyPartial: Bool
  public var energyGoal: Double
  public var water: Double
  public var waterGoal: Double

  public func matches(_ date: Date, timeZone: TimeZone = .current) -> Bool {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let parts = calendar.dateComponents([.year, .month, .day], from: date)
    guard let year = parts.year, let month = parts.month, let dayNumber = parts.day else {
      return false
    }
    return day == String(format: "%04d-%02d-%02d", year, month, dayNumber)
  }
}
