import XCTest
@testable import FormaCore

final class GoalPlanningTests: XCTestCase {
  private func plan(age: Int = 30, cm: Double = 175, kg: Double = 70,
                    coefficient: GoalPlanner.Coefficient = .female,
                    activity: GoalPlanner.Activity = .light,
                    intent: NutritionIntent = .maintain) throws -> GoalPlanner.Estimate {
    try GoalPlanner.estimate(age: age, heightCM: cm, weightKG: kg, coefficient: coefficient,
                            activity: activity, intent: intent, preserving: Goals())
  }

  func testMaintenanceAndBothCoefficients() throws {
    // (700 + 1093.75 - 150 - 161) × 1.375 = 2038.78125
    XCTAssertEqual(try plan().maintenance, 2039)
    XCTAssertEqual(try plan().targets.energy, 2040)
    XCTAssertEqual(try plan(coefficient: .male).targets.energy, 2270)
    XCTAssertLessThan(try plan(activity: .low).targets.energy, try plan(activity: .moderate).targets.energy)
    XCTAssertGreaterThan(try plan(activity: .high).targets.energy, try plan(activity: .moderate).targets.energy)
  }

  func testIntentAdjustsEnergyAndMacros() throws {
    let reduction = try plan(intent: .lose).targets
    let increase = try plan(intent: .gain).targets
    XCTAssertEqual(reduction.energy, 1830)
    XCTAssertEqual(reduction.protein, 114)
    XCTAssertEqual(increase.energy, 2140)
    XCTAssertEqual(increase.carbs, 294)
  }

  func testAllSplitsUseEnergyWithinRoundingAndPreserveOtherTargets() throws {
    var g = Goals()
    g.fiber = 32
    g.water = 2250
    g.customNutrients = ["iron": 14]
    for split in MacroSplit.allCases {
      for kcal in stride(from: 1500, through: 4500, by: 10) {
        g.energy = Double(kcal)
        let result = try split.applying(to: g)
        XCTAssertLessThanOrEqual(abs(result.macroEnergy - g.energy), 8.5)
        XCTAssertEqual(result.fiber, g.fiber)
        XCTAssertEqual(result.water, g.water)
        XCTAssertEqual(result.customNutrients, g.customNutrients)
      }
    }
  }

  func testEstimateRejectsInvalidAndOutOfScopeInputs() {
    for age in [-1, 18, 79] { XCTAssertThrowsError(try plan(age: age)) }
    for value in [Double.nan, .infinity, -1, 0, 500] {
      XCTAssertThrowsError(try plan(cm: value))
      XCTAssertThrowsError(try plan(kg: value))
    }
    XCTAssertThrowsError(try plan(kg: 50))
    XCTAssertThrowsError(try plan(kg: 60, intent: .lose))
    XCTAssertThrowsError(try plan(kg: 100, intent: .gain))
    XCTAssertThrowsError(try plan(age: 77, cm: 155, kg: 55, activity: .low))
    XCTAssertEqual(NumericInput.parse(" 68,5 "), 68.5)
  }

  func testLegacyStateIsNotForcedThroughSetup() throws {
    var old = AppState()
    old.onboarded = true
    old.name = "Alex"
    old.goals.energy = 2345
    let data = try JSONEncoder().encode(old)
    XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("\"intent\""))
    let restored = try JSONDecoder().decode(AppState.self, from: data)
    XCTAssertEqual(restored, old)
    XCTAssertNil(restored.intent)
  }

  func testConfirmOnlyWritesMetadataAndKeepsDayOverrides() throws {
    var s = AppState()
    let day = LocalDay(rawValue: "2026-12-20")
    s.dayGoals[day.rawValue] = s.goals
    s.goals.customNutrients["iron"] = 10
    s.water.append(WaterEntry(day: day, ml: 200))
    let old = s
    try s.confirmPlan(name: "  Alex ", intent: .maintain, targets: plan().targets)
    XCTAssertEqual(s.name, "Alex")
    XCTAssertEqual(s.goals.customNutrients, old.goals.customNutrients)
    XCTAssertEqual(s.goals(on: day), old.goals(on: day))
    XCTAssertEqual(s.water, old.water)
    XCTAssertTrue(s.onboarded)
    let changes = try RecordChanges(previous: old, current: s)
    XCTAssertEqual(Array(changes.writes.keys), ["metadata"])
    let data = try XCTUnwrap(changes.writes["metadata"])
    XCTAssertEqual(try JSONDecoder().decode(AppState.self, from: data), s)
    XCTAssertEqual(SnapshotDecision.compare(local: old, remote: s, baseline: old), .download)
  }

  func testInvalidPlanCannotCompleteSetup() {
    var state = AppState()
    var g = Goals()
    g.energy = .nan
    XCTAssertThrowsError(try state.confirmPlan(name: "Alex", intent: .gain, targets: g))
    XCTAssertFalse(state.onboarded)
    XCTAssertTrue(state.name.isEmpty)
  }
}
