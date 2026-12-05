import Foundation
import XCTest

@testable import FormaCore

final class WidgetSnapshotTests: XCTestCase {
  private let day = LocalDay(rawValue: "2026-03-29")
  private let previous = LocalDay(rawValue: "2026-03-28")

  func testSnapshotContainsOnlyCurrentDayAggregates() throws {
    var state = AppState()
    XCTAssertNil(state.widgetSnapshot(on: day))
    state.onboarded = true
    state.name = "Private name"
    var goals = state.goals
    goals.energy = 1950
    state.dayGoals[day.rawValue] = goals
    let food = Food(name: "Private meal", nutrients: Nutrients(["energy": 250]))
    let missing = Food(name: "Unknown", nutrients: Nutrients())
    let meal = state.meals[0].id
    state.entries = [
      try DiaryEntry(day: day, mealID: meal, food: food, amount: 100),
      try DiaryEntry(day: previous, mealID: meal, food: food, amount: 200),
      try DiaryEntry(day: day, mealID: meal, food: missing, amount: 100),
    ]
    state.water = [WaterEntry(day: previous, ml: 800), WaterEntry(day: day, ml: 250)]
    let snapshot = try XCTUnwrap(state.widgetSnapshot(on: day))
    XCTAssertEqual(snapshot.energy, 250)
    XCTAssertTrue(snapshot.energyPartial)
    XCTAssertEqual(snapshot.energyGoal, 1950)
    XCTAssertEqual(snapshot.water, 250)
    let bytes = try JSONEncoder().encode(snapshot)
    let json = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
    XCTAssertEqual(Set(json.keys), ["day", "energy", "energyPartial", "energyGoal", "water", "waterGoal"])
    XCTAssertEqual(try JSONDecoder().decode(WidgetSnapshot.self, from: bytes), snapshot)
  }

  func testEmptyAndUnknownEnergyAndLocalMidnight() throws {
    var state = AppState()
    state.onboarded = true
    let empty = try XCTUnwrap(state.widgetSnapshot(on: day))
    XCTAssertEqual(empty.energy, 0)
    XCTAssertFalse(empty.energyPartial)
    let zone = try XCTUnwrap(TimeZone(identifier: "Europe/Rome"))
    let formatter = ISO8601DateFormatter()
    let lastMinute = try XCTUnwrap(formatter.date(from: "2026-03-29T21:59:59Z"))
    XCTAssertTrue(empty.matches(lastMinute, timeZone: zone))
    XCTAssertFalse(empty.matches(lastMinute.addingTimeInterval(1), timeZone: zone))
    let food = Food(name: "Unknown", nutrients: Nutrients())
    state.entries = [try DiaryEntry(day: day, mealID: state.meals[0].id, food: food, amount: 100)]
    let unknown = try XCTUnwrap(state.widgetSnapshot(on: day))
    XCTAssertNil(unknown.energy)
    XCTAssertTrue(unknown.energyPartial)
  }
}
