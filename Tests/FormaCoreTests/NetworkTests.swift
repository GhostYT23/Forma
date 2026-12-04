import XCTest

@testable import FormaCore

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif
private final class ResponseBox: @unchecked Sendable {
  let lock = NSLock()
  private var code = 200, requests = 0
  private var bytes = Data()
  func set(code: Int, data: String) {
    lock.lock()
    defer { lock.unlock() }
    self.code = code
    bytes = Data(data.utf8)
    requests = 0
  }
  func get() -> (Int, Data) {
    lock.lock()
    defer { lock.unlock() }
    requests += 1
    return (code, bytes)
  }
  func count() -> Int {
    lock.lock()
    defer { lock.unlock() }
    return requests
  }
}
private final class MockProtocol: URLProtocol, @unchecked Sendable {
  static let response = ResponseBox()
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() {
    let (code, data) = Self.response.get()
    let r = HTTPURLResponse(
      url: request.url!, statusCode: code, httpVersion: nil, headerFields: ["Retry-After": "120"])!
    client?.urlProtocol(self, didReceive: r, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: data)
    client?.urlProtocolDidFinishLoading(self)
  }
  override func stopLoading() {}
}
final class NetworkTests: XCTestCase, @unchecked Sendable {
  func provider() -> OpenFoodFacts {
    let c = URLSessionConfiguration.ephemeral
    c.protocolClasses = [MockProtocol.self]
    return OpenFoodFacts(session: URLSession(configuration: c))
  }
  func testRepeatedProductUsesCacheAndOtherBarcodeStillRespectsThrottle() async throws {
    MockProtocol.response.set(
      code: 200,
      data:
        #"{"product":{"code":"4006381333931","product_name":"Fixture","nutriments":{"energy-kcal_100g":123}}}"#
    )
    let p = provider()
    let f = try await p.product(barcode: "4006381333931")
    XCTAssertEqual(f.nutrients[.energy], 123)
    let cached = try await p.product(barcode: "4006381333931")
    XCTAssertEqual(cached, f)
    do {
      _ = try await p.product(barcode: "3017620422003")
      XCTFail()
    } catch {
      guard case FormaError.rateLimited = error else { return XCTFail("Wrong error \(error)") }
    }
    XCTAssertEqual(MockProtocol.response.count(), 1)
  }
  func testSearchCachePreventsDuplicateRequests() async throws {
    MockProtocol.response.set(
      code: 200, data: #"{"products":[{"code":"4006381333931","product_name":"Fixture"}]}"#)
    let p = provider()
    let first = try await p.search("yogurt", page: 1)
    let second = try await p.search("yogurt", page: 1)
    XCTAssertEqual(first, second)
    XCTAssertEqual(MockProtocol.response.count(), 1)
  }
  func test429HonorsRetryAfter() async throws {
    MockProtocol.response.set(code: 429, data: "{}")
    let p = provider()
    do {
      _ = try await p.search("yogurt", page: 1)
      XCTFail()
    } catch { XCTAssertEqual(error as? FormaError, .rateLimited(120)) }
    do {
      _ = try await p.product(barcode: "4006381333931")
      XCTFail()
    } catch { guard case FormaError.rateLimited = error else { return XCTFail() } }
    XCTAssertEqual(MockProtocol.response.count(), 1)
  }
  func test404AndServerFailure() async throws {
    MockProtocol.response.set(code: 404, data: "{}")
    do {
      _ = try await provider().product(barcode: "4006381333931")
      XCTFail()
    } catch { XCTAssertEqual(error as? FormaError, .notFound) }
    MockProtocol.response.set(code: 500, data: "{}")
    do {
      _ = try await provider().search("yogurt", page: 1)
      XCTFail()
    } catch { guard case FormaError.unavailable = error else { return XCTFail() } }
  }
}

extension NetworkTests {
  func testOfflineSearchImmediatelyAfterRemoteLimit() async throws {
    let catalog = Catalog()
    try await catalog.load()
    MockProtocol.response.set(code: 429, data: "{}")
    let remote = provider()
    do {
      _ = try await remote.search("marca", page: 1)
      XCTFail("Expected provider rate limit")
    } catch { XCTAssertEqual(error as? FormaError, .rateLimited(120)) }
    let products = await catalog.search("pollo", limit: 3)
    XCTAssertTrue(products.contains { $0.id == "usda:171077" })
    XCTAssertEqual(MockProtocol.response.count(), 1)
  }
  func testUnavailableServerIsNotReportedAsRateLimit() async throws {
    MockProtocol.response.set(code: 503, data: "{}")
    let remote = provider()
    for _ in 0..<2 {
      do {
        _ = try await remote.search("marca", page: 1)
        XCTFail("Expected unavailability")
      } catch {
        guard case FormaError.unavailable = error else { return XCTFail("Wrong error: \(error)") }
      }
    }
    XCTAssertEqual(MockProtocol.response.count(), 1)
  }
  func testRetryAfterShortDelayAndHTTPDate() {
    XCTAssertEqual(OpenFoodFacts.retryDelay("7"), 7)
    XCTAssertEqual(
      OpenFoodFacts.retryDelay(
        "Thu, 01 Jan 1970 00:00:10 GMT", now: Date(timeIntervalSince1970: 4)), 6)
    XCTAssertNil(OpenFoodFacts.retryDelay("invalid"))
  }
}
