import Foundation
import XCTest

@testable import FormaCore

final class TimingTests: XCTestCase, @unchecked Sendable {
  func testRepresentativeWorkload() async throws {
    let clock = ContinuousClock()
    let catalog = Catalog()
    let loadStart = clock.now
    try await catalog.load()
    print("TIMING load", loadStart.duration(to: clock.now))
    let queries = ["", "p", "po", "pol", "pollo", "petto di pollo", "ri", "riso", "chiken breast"]
    var checksum = 0
    for _ in 0..<3 {
      let start = clock.now
      for q in queries { checksum += await catalog.search(q).count }
      print("TIMING search9", start.duration(to: clock.now))
    }
    var s = AppState()
    let utc = TimeZone(secondsFromGMT: 0)!
    let end = Date(timeIntervalSince1970: 1_750_000_000)
    let f = Food(name: "Test", nutrients: Nutrients(["energy": 140, "protein": 21]))
    for offset in 0..<730 {
      let day = LocalDay(end.addingTimeInterval(Double(-offset * 86400)), timeZone: utc)
      for _ in 0..<10 {
        s.entries.append(try DiaryEntry(day: day, mealID: s.meals[0].id, food: f, amount: 100))
      }
    }
    for _ in 0..<3 {
      let start = clock.now
      let points = Statistics.dailyEnergy(state: s, end: end, days: 90, timeZone: utc)
      print("TIMING energy90", start.duration(to: clock.now))
      XCTAssertEqual(points.count, 90)
      XCTAssertEqual(points.first?.value, 1400)
    }
    XCTAssertGreaterThan(checksum, 0)
  }
}
