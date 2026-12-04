import XCTest

@testable import FormaCore

final class LivePayloadTests: XCTestCase {
  func data(_ file: String) throws -> Data {
    guard let path = ProcessInfo.processInfo.environment["FORMA_LIVE_FIXTURES"] else {
      throw XCTSkip("Set FORMA_LIVE_FIXTURES after running Scripts/check_live_api.py")
    }
    return try Data(contentsOf: URL(fileURLWithPath: path).appendingPathComponent(file + ".json"))
  }
  func testRealStagingBarcodePayload() throws {
    let f = try OFFParser.product(data("product"))
    XCTAssertEqual(f.barcode, "3017620422003")
    XCTAssertFalse(f.name.isEmpty)
    XCTAssertNotNil(f.nutrients[.energy])
    XCTAssertEqual(f.source, "Open Food Facts")
  }
  func testRealStagingSearchPayload() throws {
    let f = try OFFParser.search(data("search"))
    XCTAssertFalse(f.isEmpty)
    XCTAssertTrue(f.allSatisfy { !$0.name.isEmpty })
  }
}
