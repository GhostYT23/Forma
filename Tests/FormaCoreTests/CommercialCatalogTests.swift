import XCTest
@testable import FormaCore

final class CommercialCatalogTests: XCTestCase, @unchecked Sendable {
  func testActualRetailCodesResolveWithLabelData() async throws {
    let catalog = Catalog()
    for (code, name, kcal) in [
      ("8076809513753", "PESTO", 492.0),
      ("8000500310427", "B-ready", 515.0),
      ("5449000000996", "Coca-Cola", 44.0),
    ] {
      let result = try await catalog.commercialProduct(barcode: code)
      let food = try XCTUnwrap(result)
      XCTAssertTrue(food.name.localizedCaseInsensitiveContains(name))
      XCTAssertEqual(food.barcode, code)
      XCTAssertEqual(food.source, "Open Food Facts")
      XCTAssertEqual(food.nutrients[.energy], kcal)
    }
    let absent = try await catalog.commercialProduct(barcode: "0000000000000")
    XCTAssertNil(absent)
  }

  func testUPCEUsesSymbologyToExpandBeforeChecksum() throws {
    XCTAssertEqual(try Barcode.expandedUPCE("04252614"), try Barcode.canonical("042100005264"))
    XCTAssertThrowsError(try Barcode.expandedUPCE("04252615"))
    XCTAssertEqual(try Barcode.canonical("96385074"), "96385074")
  }
}
