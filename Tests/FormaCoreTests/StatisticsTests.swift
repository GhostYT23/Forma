import XCTest

@testable import FormaCore

final class StatisticsTests: XCTestCase {
  func date(_ s: String) -> Date { ISO8601DateFormatter().date(from: s)! }
  func testWeightAveragesDaysNotAllSamples() {
    let values = [
      BodyEntry(date: date("2026-11-01T08:00:00Z"), kg: 80),
      BodyEntry(date: date("2026-11-01T10:00:00Z"), kg: 82),
      BodyEntry(date: date("2026-11-02T08:00:00Z"), kg: 83),
    ]
    let daily = Statistics.dailyWeight(values)
    XCTAssertEqual(daily.count, 2)
    XCTAssertEqual(daily[0].value, 81)
    XCTAssertEqual(Statistics.rollingWeight(values).last?.value, 82)
  }
  func testRollingWindowDoesNotBridgeLargeGap() {
    let values = [
      BodyEntry(date: date("2026-11-01T08:00:00Z"), kg: 80),
      BodyEntry(date: date("2026-11-12T08:00:00Z"), kg: 83),
    ]
    XCTAssertEqual(Statistics.rollingWeight(values).last?.value, 83)
  }
  func testEnergyDoesNotFillMissingDaysWithZero() throws {
    var s = AppState()
    let d = date("2026-11-14T12:00:00Z")
    let f = Food(name: "Fixture", nutrients: Nutrients(["energy": 200]))
    s.entries = [try DiaryEntry(day: LocalDay(d), mealID: s.meals[0].id, food: f, amount: 100)]
    let points = Statistics.dailyEnergy(state: s, end: d, days: 7)
    XCTAssertEqual(points.count, 1)
    XCTAssertEqual(points[0].value, 200)
  }
}

final class CatalogScopeTests: XCTestCase, @unchecked Sendable {
  func testFavoriteScopeAppliedBeforeLimit() async throws {
    let catalog = Catalog()
    try await catalog.load()
    let results = await catalog.search("", allowedIDs: ["usda:171077"], limit: 1)
    XCTAssertEqual(results.map(\.id), ["usda:171077"])
  }
  func testCannotRemoveOnlyVisibleMeal() throws {
    var state = AppState()
    state.meals[1].hidden = true
    state.meals[2].hidden = true
    try state.removeMeal(state.meals[0].id, movingTo: state.meals[1].id)
    XCTAssertThrowsError(try state.validate())
  }
}
