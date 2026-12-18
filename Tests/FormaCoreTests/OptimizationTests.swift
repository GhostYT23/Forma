import XCTest

@testable import FormaCore

final class OptimizationTests: XCTestCase, @unchecked Sendable {
  func testNewItalianStaplesAndRenamedFood() async throws {
    let catalog = Catalog()
    try await catalog.load()
    for (query, id) in [
      ("passata", "170460"), ("alici fresche", "174182"), ("pasta integrale secca", "169738"),
      ("fiocchi di latte", "172182"), ("burro di arachidi", "172470"),
    ] {
      let results = await catalog.search(query, limit: 5)
      XCTAssertTrue(results.contains { $0.id == "usda:" + id }, query)
    }
    let old = Food(name: "Spuntino vecchio", nutrients: Nutrients(["energy": 100]))
    var new = old
    new.name = "Merenda personale"
    let stale = await catalog.search("spuntino vecchio", extras: [new, old], allowedIDs: [old.id])
    XCTAssertTrue(stale.isEmpty)
    let fresh = await catalog.search("merenda", extras: [new, old], allowedIDs: [old.id])
    XCTAssertEqual(fresh, [new])
  }

  func testLimitedBrowseMatchesFullPersonalizedOrder() async throws {
    let catalog = Catalog()
    try await catalog.load()
    let extra = Food(name: "Personalizzato", nutrients: Nutrients(["energy": 95]))
    let favs: Set<String> = ["usda:171077", "usda:170460", extra.id]
    let recents = ["usda:169703", "usda:171077"]
    let all = await catalog.search(
      "", extras: [extra], favorites: favs, recent: recents, limit: 10000)
    for limit in [0, 1, 25, 80] {
      let page = await catalog.search(
        "", extras: [extra], favorites: favs, recent: recents, limit: limit)
      XCTAssertEqual(page.map(\.id), all.prefix(limit).map(\.id))
    }
  }

  func testTopResultsMatchUnboundedOrderAcrossPrefixesAndTypos() async throws {
    let catalog = Catalog()
    try await catalog.load()
    let extra = Food(name: "Pollo al curry", nutrients: Nutrients(["energy": 120]))
    let favorites: Set<String> = [extra.id, "usda:171077"]
    for query in ["p", "po", "pollo", "chiken breast", "caffè", "di", "riso", "zzzzzz"] {
      func results(_ limit: Int) async -> [String] {
        await catalog.search(query, extras: [extra], favorites: favorites, recent: ["usda:171052"],
                             limit: limit).map(\.id)
      }
      let all = await results(10000)
      for limit in [0, 1, 2, 15, 80] {
        let page = await results(limit)
        XCTAssertEqual(page, Array(all.prefix(limit)), "\(query), limit \(limit)")
      }
    }
  }

  func testRecordChangesEncodeOnlyTouchedRecordsAndRetainSchema() throws {
    let food = Food(name: "Etichetta", nutrients: Nutrients(["energy": 100]))
    var old = AppState()
    old.entries = try (0..<12).map { _ in
      try DiaryEntry(day: LocalDay(Date()), mealID: old.meals[0].id, food: food, amount: 100)
    }
    old.body = [BodyEntry(date: Date(), kg: 80)]
    let first = try RecordChanges(previous: nil, current: old)
    XCTAssertEqual(first.writes.count, 14)
    var disk = first.writes
    var new = old
    try new.entries[3].setAmount(120)
    new.entries.removeLast()
    new.cachedFoods = [food]
    new.body = []
    new.workouts = [Workout(name: "Seduta")]
    new.name = "Giacomo"
    let delta = try RecordChanges(previous: old, current: new)
    XCTAssertEqual(
      Set(delta.writes.keys),
      [
        "metadata", "diary:\(old.entries[3].id)", "cache:\(food.id)",
        "workout:\(new.workouts[0].id)",
      ])
    XCTAssertEqual(delta.removals, ["body:\(old.body[0].id)", "diary:\(old.entries.last!.id)"])
    for key in delta.removals { disk.removeValue(forKey: key) }
    disk.merge(delta.writes) { _, new in new }
    let full = try RecordChanges(previous: nil, current: new)
    XCTAssertEqual(Set(disk.keys), Set(full.writes.keys))
    for (key, bytes) in disk {
      let left = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? NSDictionary)
      let right = try XCTUnwrap(
        JSONSerialization.jsonObject(with: XCTUnwrap(full.writes[key])) as? NSDictionary)
      XCTAssertEqual(left, right)
    }
    let unchanged = try RecordChanges(previous: new, current: new)
    XCTAssertTrue(unchanged.writes.isEmpty && unchanged.removals.isEmpty)
  }

  func testDuplicateMeasurementIDsRejectedBeforeWrite() {
    var state = AppState()
    let body = BodyEntry(date: Date(), kg: 80)
    state.body = [body, body]
    XCTAssertThrowsError(try RecordChanges(previous: nil, current: state))
  }

  func testPeriodCountsUniqueDaysAndRanksKnownValuesIncludingZero() throws {
    var state = AppState()
    let day = LocalDay(rawValue: "2026-11-20")
    state.completeDays.insert(day.rawValue)
    state.entries = try [0, 30, 20, 30, 10].map {
      try DiaryEntry(
        day: day, mealID: state.meals[0].id,
        food: Food(name: "Fixture", nutrients: Nutrients(["iron": Double($0)])), amount: 100)
    }
    state.entries[2].total.partial.insert("iron")
    let period = DiaryPeriod(state: state, days: Array(repeating: day, count: 7))
    let c = NutrientCoverage(period.entries, nutrient: .iron)
    XCTAssertEqual(c.knownEntries, 4)
    XCTAssertEqual(c.total, 90)
    XCTAssertEqual(period.assessment(coverage: c, reference: 10).average, 90)
    XCTAssertEqual(period.assessment(coverage: c, reference: 10).status, .insufficient)
    XCTAssertEqual(
      period.topSources(for: .iron).map(\.id),
      [state.entries[1].id, state.entries[3].id, state.entries[2].id])
    XCTAssertTrue(period.topSources(for: .vitaminD).isEmpty)
  }

  func testEnergyRangeHandlesClockChangeAndDistinguishesZeroFromUnknown() throws {
    let tz = try XCTUnwrap(TimeZone(identifier: "Europe/Rome"))
    let end = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-03-30T21:40:00Z"))
    var state = AppState()
    for (day, kcal) in [
      ("2026-03-27", 500.0), ("2026-03-28", nil), ("2026-03-29", 0), ("2026-03-30", 25),
      ("2026-03-30", nil), ("2026-03-31", 200),
    ] {
      var nutrients = Nutrients()
      nutrients[.energy] = kcal
      state.entries.append(
        try DiaryEntry(
          day: LocalDay(rawValue: day), mealID: state.meals[0].id,
          food: Food(name: "Test", nutrients: nutrients), amount: 100))
    }
    let points = Statistics.dailyEnergy(state: state, end: end, days: 3, timeZone: tz)
    XCTAssertEqual(points.map(\.value), [0, 25])
    XCTAssertEqual(
      points.map { LocalDay($0.date, timeZone: tz).rawValue }, ["2026-03-29", "2026-03-30"])
  }

  func testPreviousWorkoutExcludesFutureUnfinishedAndWarmups() {
    let exercise = Exercise.library[0]
    func workout(_ time: Double, _ kg: Double, warmup: Bool = false) -> Workout {
      var w = Workout(name: "Panca")
      w.start = Date(timeIntervalSince1970: time)
      w.end = w.start.addingTimeInterval(5)
      var set = WorkoutSet(kg: kg, reps: 8, completed: true)
      set.kind = warmup ? .warmup : .working
      w.exercises = [WorkoutExercise(exercise: exercise, sets: [set])]
      return w
    }
    let current = workout(50, 80)
    var unfinished = workout(48, 300)
    unfinished.end = nil
    let sets = current.previousSets(in: [
      workout(65, 95), current, unfinished, workout(40, 20, warmup: true), workout(20, 70),
      workout(10, 60),
    ])
    XCTAssertEqual(sets[exercise.id]?.kg, 70)
  }
}
