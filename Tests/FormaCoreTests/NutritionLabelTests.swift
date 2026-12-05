import XCTest

@testable import FormaCore

final class NutritionLabelTests: XCTestCase {
  func testColumnsAndUnits() throws {
    let labels = NutritionLabelParser.columns(
      in: """
        Dichiarazione nutrizionale
        Per 100 ml | per porzione (250 ml)
        Energia 210 kJ / 50 kcal | 523 kJ / 125 kcal
        Grassi 1,3 g | 3,25 g
        di cui acidi grassi saturi 0,7 g | 1,75 g
        Sale 45 mg | 112,5 mg
        Vitamina B12 1 µg | 2,5 µg
        """)
    XCTAssertEqual(labels.count, 2)
    let first = try XCTUnwrap(labels.first)
    let second = try XCTUnwrap(labels.last)
    XCTAssertEqual(first.basis, .ml)
    XCTAssertEqual(second.basis, .portion)
    XCTAssertEqual(first.nutrients[.energy], 50)
    XCTAssertEqual(second.nutrients[.energy], 125)
    XCTAssertEqual(first.nutrients[.fat], 1.3)
    XCTAssertEqual(first.nutrients[.saturated], 0.7)
    XCTAssertEqual(try XCTUnwrap(first.nutrients[.salt]), 0.045, accuracy: 1e-8)
    XCTAssertEqual(second.nutrients[.b12], 2.5)
  }

  func testBoundsMissingUnitsAndAmbiguousRowsStayUnknown() throws {
    let labels = NutritionLabelParser.columns(
      in: """
        per 100 g / per porzione (20 g)
        Proteine 10 g | 2 g
        Sale < 0,01 g | < 0,01 g
        Fibre 1 g
        Grassi 12 3 g
        Carboidrati 42 g | 8,4 g | 12%
        Energia 40 kJ | 8 kJ
        Zuccheri 0 g | 0 g
        """)
    let first = try XCTUnwrap(labels.first)
    XCTAssertEqual(first.nutrients.values, ["protein": 10, "sugar": 0])
    XCTAssertTrue(NutritionLabelParser.columns(in: "Proteine 10 g").isEmpty)
    XCTAssertTrue(NutritionLabelParser.columns(in: "Per 100 g\nSale 12 IU").isEmpty)
    XCTAssertTrue(NutritionLabelParser.columns(in: "Per 100 g\nGrassi 14 g\nGrassi 42 g").isEmpty)
  }

  func testScaledReferenceAndStackedEnergy() throws {
    let column = try XCTUnwrap(
      NutritionLabelParser.columns(
        in: """
          per 25 g
          Energia 126 kJ
          30 kcal
          Proteine 2 g
          """
      ).first)
    XCTAssertEqual(column.basis, .g)
    XCTAssertEqual(column.nutrients[.energy], 30)
    XCTAssertEqual(column.valueForFood(2), 8)
  }
}
