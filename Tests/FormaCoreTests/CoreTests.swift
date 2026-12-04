import XCTest

@testable import FormaCore

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif
final class CoreTests: XCTestCase, @unchecked Sendable {
  let meal = UUID(), day = LocalDay(rawValue: "2026-11-14")
  func food(_ v: [String: Double] = ["energy": 120, "protein": 22.5, "carbs": 0, "fat": 2.6])
    -> Food
  { Food(name: "Test fixture", nutrients: Nutrients(v)) }
  func entry(_ f: Food, amount: Double = 100) throws -> DiaryEntry {
    try DiaryEntry(day: day, mealID: meal, food: f, amount: amount)
  }
  func testScalingAndMissingVersusZero() throws {
    let n = try food().nutrition(for: 180)
    XCTAssertEqual(n[.energy], 216)
    XCTAssertEqual(n[.protein], 40.5)
    XCTAssertNil(n[.vitaminC])
    XCTAssertEqual(n[.carbs], 0)
  }
  func testInvalidInputs() {
    for n in [0.0, -1, Double.nan, Double.infinity] {
      XCTAssertThrowsError(try food().nutrition(for: n))
    }
    var f = food()
    f.referenceAmount = 0
    XCTAssertThrowsError(try f.nutrition(for: 100))
    XCTAssertThrowsError(try food(["energy": -1]).nutrition(for: 100))
    XCTAssertThrowsError(try food(["energy": Double.greatestFiniteMagnitude]).nutrition(for: 1000))
  }
  func testNoPrematureRounding() throws {
    XCTAssertEqual(
      try food(["protein": 0.3333]).nutrition(for: 33.33)[.protein]!, 0.11108889, accuracy: 1e-10)
  }
  func testPartialAggregation() {
    let n = Nutrients.sum([Nutrients(["protein": 10, "vitaminC": 30]), Nutrients(["protein": 5])])
    XCTAssertEqual(n[.protein], 15)
    XCTAssertEqual(n[.vitaminC], 30)
    XCTAssertTrue(n.partial.contains("vitaminC"))
    XCTAssertFalse(n.partial.contains("protein"))
    XCTAssertNil(Nutrients.sum([Nutrients(), Nutrients()])[.energy])
    XCTAssertTrue(Nutrients.sum([]).partial.isEmpty)
  }
  func testPartialPropagation() throws {
    let n = Nutrients(["vitaminC": 10], partial: ["vitaminC"])
    XCTAssertTrue(try n.scaled(by: 0.5).partial.contains("vitaminC"))
  }
  func testHistoricalSnapshotAndEdit() throws {
    var f = food()
    var e = try entry(f)
    f.nutrients[.energy] = 900
    XCTAssertEqual(e.total[.energy], 120)
    try e.setAmount(200)
    XCTAssertEqual(e.total[.energy], 240)
    XCTAssertThrowsError(try e.setAmount(-1))
    XCTAssertEqual(e.amount, 200)
  }
  func testCopyNewIdentity() throws {
    let e = try entry(food())
    let c = e.copied(to: LocalDay(rawValue: "2026-11-15"))
    XCTAssertNotEqual(c.id, e.id)
    XCTAssertEqual(c.total, e.total)
    XCTAssertNotEqual(c.day, e.day)
  }
  func testRecipeServingAndUnknownIngredients() throws {
    let r = Recipe(
      name: "Fixture",
      ingredients: [
        RecipeIngredient(food: food(), amount: 200),
        RecipeIngredient(food: food(["energy": 900, "fat": 100]), amount: 10),
      ], servings: 3)
    let f = try r.food()
    XCTAssertEqual(f.basis, .portion)
    XCTAssertEqual(f.nutrients[.energy]!, 110, accuracy: 1e-9)
    XCTAssertTrue(f.nutrients.partial.contains("protein"))
  }
  func testRecipeYieldAndHistoricalSnapshot() throws {
    var r = Recipe(
      name: "Fixture", ingredients: [RecipeIngredient(food: food(), amount: 200)], servings: 2,
      yieldGrams: 150)
    let f = try r.food()
    let e = try entry(f, amount: 75)
    XCTAssertEqual(f.nutrients[.energy], 160)
    XCTAssertEqual(f.portions[0].amount, 75)
    r.yieldGrams = 200
    XCTAssertEqual(e.total[.energy], 120)
    XCTAssertEqual(try r.food().nutrients[.energy], 120)
  }
  func testInvalidRecipes() {
    for v in [0.0, -1, Double.nan] {
      XCTAssertThrowsError(
        try Recipe(
          name: "X", ingredients: [RecipeIngredient(food: food(), amount: 100)], servings: v
        ).food())
    }
    XCTAssertThrowsError(try Recipe(name: "X", ingredients: [], servings: 1).food())
  }
  func testVolumeDoesNotConvertToMass() throws {
    var f = food()
    f.basis = .ml
    XCTAssertEqual(try f.nutrition(for: 250)[.energy], 300)
    XCTAssertEqual(f.basis, .ml)
  }
  func testBarcodeCanonicalization() throws {
    XCTAssertEqual(try Barcode.canonical("036000291452"), "0036000291452")
    XCTAssertEqual(try Barcode.canonical(" 0036000291452 \n"), "0036000291452")
    XCTAssertEqual(try Barcode.canonical("96385074"), "96385074")
  }
  func testInvalidBarcodes() {
    for s in ["123", "4006381333932", "abcdefghijklm", "１２３４５６７８"] {
      XCTAssertThrowsError(try Barcode.canonical(s))
    }
  }
  func testLocaleInput() {
    XCTAssertEqual(NumericInput.parse(" 180,5 "), 180.5)
    XCTAssertNil(NumericInput.parse("nan"))
    XCTAssertNil(NumericInput.parse("inf"))
    XCTAssertNil(NumericInput.parse("1,2,3"))
  }
  func testTimezoneAndDST() {
    let date = ISO8601DateFormatter().date(from: "2026-11-14T23:30:00Z")!
    let zone = TimeZone(identifier: "Europe/Rome")!
    XCTAssertEqual(LocalDay(date, timeZone: zone).rawValue, "2026-11-15")
    XCTAssertEqual(LocalDay(date, timeZone: TimeZone(secondsFromGMT: 0)!).rawValue, "2026-11-14")
    let a = ISO8601DateFormatter().date(from: "2026-10-25T00:30:00Z")!
    XCTAssertEqual(
      LocalDay(a, timeZone: zone), LocalDay(a.addingTimeInterval(3600), timeZone: zone))
  }
  func testMoveMealPreservesHistory() throws {
    var s = AppState()
    let from = s.meals[0].id
    let to = s.meals[1].id
    s.entries = [try DiaryEntry(day: day, mealID: from, food: food(), amount: 100)]
    try s.removeMeal(from, movingTo: to)
    try s.validate()
    XCTAssertEqual(s.entries[0].mealID, to)
    XCTAssertEqual(s.entries[0].total[.energy], 120)
    XCTAssertThrowsError(try s.removeMeal(to, movingTo: to))
  }
  func testCopyDayAndOrphanValidation() throws {
    var s = AppState()
    s.entries = [try DiaryEntry(day: day, mealID: s.meals[0].id, food: food(), amount: 100)]
    let target = LocalDay(rawValue: "2026-11-15")
    s.copyDay(day, to: target)
    XCTAssertEqual(s.entries(on: target).count, 1)
    try s.validate()
    s.entries.append(try entry(food()))
    XCTAssertThrowsError(try s.validate())
  }
  func testDayGoalsOverride() {
    var s = AppState()
    var g = Goals()
    g.energy = 3000
    s.dayGoals[day.rawValue] = g
    XCTAssertEqual(s.goals(on: day).energy, 3000)
    XCTAssertEqual(s.goals(on: LocalDay(rawValue: "2026-11-13")).energy, 2200)
  }
  func testCoverageIncludesKnownZero() throws {
    let c = NutrientCoverage(
      [try entry(food(["vitaminC": 0])), try entry(food())], nutrient: .vitaminC)
    XCTAssertEqual(c.total, 0)
    XCTAssertEqual(c.ratio, 0.5)
  }
  func testAssessmentRequiresCompleteKnownDays() throws {
    var s = AppState()
    let days = (1...7).map { LocalDay(rawValue: "2026-11-\(10+$0)") }
    for d in days {
      s.entries.append(
        try DiaryEntry(day: d, mealID: s.meals[0].id, food: food(["vitaminC": 20]), amount: 100))
    }
    XCTAssertEqual(
      IntakeAssessment.assess(state: s, days: days, nutrient: .vitaminC, reference: 80).status,
      .insufficient)
    s.completeDays = Set(days.map(\.rawValue))
    let a = IntakeAssessment.assess(state: s, days: days, nutrient: .vitaminC, reference: 80)
    XCTAssertEqual(a.status, .below)
    XCTAssertEqual(a.average, 20)
    s.entries[0].total.values.removeValue(forKey: "vitaminC")
    XCTAssertEqual(
      IntakeAssessment.assess(state: s, days: days, nutrient: .vitaminC, reference: 80).status,
      .insufficient)
    XCTAssertEqual(
      IntakeAssessment.assess(state: s, days: days, nutrient: .vitaminC, reference: nil).status,
      .noReference)
  }
  func testWorkoutVolumeAndEstimate() {
    let s = WorkoutSet(kg: 80, reps: 8, completed: true)
    XCTAssertEqual(s.volume, 640)
    XCTAssertEqual(s.estimated1RM!, 101.3333333, accuracy: 0.001)
    XCTAssertEqual(WorkoutSet(kg: 100, reps: 1, completed: true).estimated1RM, 100)
    XCTAssertNil(WorkoutSet(kg: 50, reps: 20, completed: true).estimated1RM)
  }
  func testAssistanceWarmupAndIncompleteExcluded() {
    var s = WorkoutSet(kg: -20, reps: 10, completed: true)
    XCTAssertEqual(s.volume, 0)
    XCTAssertNil(s.estimated1RM)
    s.kg = 80
    s.kind = .warmup
    XCTAssertEqual(s.volume, 0)
    XCTAssertNil(s.estimated1RM)
    s.kind = .working
    s.completed = false
    XCTAssertEqual(s.volume, 0)
  }
  func testRoutineResetsIDsAndCompletion() {
    let set = WorkoutSet(kg: 70, reps: 8, completed: true)
    let item = WorkoutExercise(exercise: Exercise.library[0])
    let r = Routine(
      name: "Push", exercises: [WorkoutExercise(exercise: item.exercise, sets: [set])])
    let w = r.start()
    XCTAssertNotEqual(w.exercises[0].sets[0].id, set.id)
    XCTAssertFalse(w.exercises[0].sets[0].completed)
    XCTAssertEqual(w.exercises[0].sets[0].kg, 70)
  }
  func testPersistenceRoundtrip() async throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      .appendingPathComponent("state.json")
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
    var s = AppState()
    s.entries = [try DiaryEntry(day: day, mealID: s.meals[0].id, food: food(), amount: 180)]
    s.workouts = [Workout(name: "In progress")]
    try await JSONStateRepository(url: url).save(s)
    let loaded = try await JSONStateRepository(url: url).load()
    XCTAssertEqual(loaded, s)
  }
  func testFutureAndCorruptArchivesPreserved() async throws {
    for text in ["{\"version\":99}", "corrupt"] {
      let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? FileManager.default.removeItem(at: url) }
      let data = Data(text.utf8)
      try data.write(to: url)
      do {
        _ = try await JSONStateRepository(url: url).load()
        XCTFail("Must fail")
      } catch {}
      XCTAssertEqual(try Data(contentsOf: url), data)
    }
  }
  func testRealCatalogAndChicken() async throws {
    let c = Catalog()
    try await c.load()
    let count = await c.count
    XCTAssertEqual(count, 7793)
    let results = await c.search("petto di pollo")
    let raw = try XCTUnwrap(results.first { $0.id == "usda:171077" })
    XCTAssertTrue(raw.name.contains("crudo"))
    XCTAssertEqual(try raw.nutrition(for: 180)[.energy]!, 216, accuracy: 0.1)
    XCTAssertEqual(raw.license, "CC0-1.0")
    XCTAssertTrue(results.contains { $0.id == "usda:171477" })
  }
  func testSearchAccentsCaseAndTypo() async throws {
    let c = Catalog()
    try await c.load()
    let a = await c.search("CAFFÈ")
    let b = await c.search("caffe")
    XCTAssertEqual(a.map(\.id), b.map(\.id))
    let typo = await c.search("chiken breast")
    XCTAssertFalse(typo.isEmpty)
  }
  func testCatalogProvenanceAndMissingNutrients() async throws {
    let c = Catalog()
    try await c.load()
    let foods = await c.search("", limit: 10000)
    XCTAssertEqual(foods.count, 7793)
    for f in foods {
      XCTAssertFalse(f.sourceURL.isEmpty)
      XCTAssertNil(f.nutrients[.biotin])
      _ = try f.nutrition(for: 100)
    }
  }
  func testOFFNormalizationAndDeclaredCalories() throws {
    let f = try OFFParser.product(
      Data(
        #"{"product":{"code":"4006381333931","product_name":"Fixture","nutriments":{"energy-kcal_100g":100,"proteins_100g":2,"carbohydrates_100g":3,"fat_100g":4,"sodium_100g":0.04,"vitamin-c_100g":0.012,"vitamin-b12_100g":0.000002,"calcium_100g":0.12}}}"#
          .utf8))
    XCTAssertEqual(f.nutrients[.energy], 100)
    XCTAssertEqual(f.nutrients[.sodium], 40)
    XCTAssertEqual(f.nutrients[.vitaminC], 12)
    XCTAssertEqual(f.nutrients[.b12], 2)
    XCTAssertEqual(f.nutrients[.calcium], 120)
    XCTAssertNil(f.nutrients[.iron])
  }
  func testOFFKJAndUnknownProduct() throws {
    let f = try OFFParser.product(
      Data(
        #"{"product":{"code":"4006381333931","product_name":"Fixture","nutriments":{"energy_100g":418.4,"proteins_100g":-1,"fat_100g":"oops"}}}"#
          .utf8))
    XCTAssertEqual(f.nutrients[.energy]!, 100, accuracy: 1e-8)
    XCTAssertNil(f.nutrients[.protein])
    XCTAssertNil(f.nutrients[.fat])
    XCTAssertThrowsError(try OFFParser.product(Data(#"{"status":0}"#.utf8)))
  }
  func testOFFSearchDeduplication() throws {
    let data = Data(
      #"{"products":[{"code":"123","product_name":"Fixture"},{"code":"123","product_name":"Fixture"},{"product_name":"Missing ID"}]}"#
        .utf8)
    XCTAssertEqual(try OFFParser.search(data).count, 1)
  }
  func testSearchPerformance() async throws {
    let c = Catalog()
    try await c.load()
    let start = Date()
    for q in ["pollo", "riso", "petto di pollo", "latte", "avena", "banana"] {
      _ = await c.search(q)
    }
    let elapsed = Date().timeIntervalSince(start)
    print("CATALOG_BENCHMARK six queries seconds: \(elapsed)")
    XCTAssertLessThan(elapsed, 3)
  }
}
