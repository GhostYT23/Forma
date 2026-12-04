import XCTest

@testable import FormaCore

final class LocalStaplesTests: XCTestCase, @unchecked Sendable {
  func testChickenOnFreshLaunchBeforeAnyFoodIsLogged() async throws {
    let catalog = Catalog()
    try await catalog.load()
    let first = await catalog.search("  POLLO ", limit: 4)
    XCTAssertEqual(first.map(\.id), ["usda:171052", "usda:171077", "usda:171054", "usda:171477"])
    XCTAssertEqual(try first[1].nutrition(for: 180)[.energy], 216)
  }

  func testCommonItalianNamesAndPluralForms() async throws {
    let catalog = Catalog()
    try await catalog.load()
    for (query, wanted) in [
      ("cosce di pollo", "usda:173619"), ("fettine di pollo", "usda:171077"),
      ("petto di tacchino", "usda:171098"), ("fiocchi di avena", "usda:173904"),
      ("pasta cotta", "usda:168928"), ("riso integrale", "usda:169703"),
      ("ceci cotti", "usda:173757"), ("albumi", "usda:172183"), ("salmone crudo", "usda:173686"),
      ("uova sode", "usda:173424"), ("zucchine", "usda:169291"), ("pane integrale", "usda:172688"),
    ] {
      let foods = await catalog.search(query, limit: 5)
      XCTAssertTrue(foods.contains { $0.id == wanted }, "\(query): \(foods.map(\.name))")
    }
  }

  func testOldDiarySnapshotDoesNotOverrideNewCatalogTitle() async throws {
    let catalog = Catalog()
    try await catalog.load()
    let original = await catalog.search("pollo", limit: 1)
    var old = try XCTUnwrap(original.first)
    old.name = old.originalName
    let results = await catalog.search("pollo", extras: [old], limit: 1)
    XCTAssertEqual(results.first?.name, "Pollo crudo, solo carne")
    XCTAssertEqual(old.name, old.originalName)
  }
}
