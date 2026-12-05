import Foundation

extension Catalog {
  /// Reads only the matching OFF record. The packaged index has one TSV per check digit.
  public func commercialProduct(barcode: String) throws -> Food? {
    let code = try Barcode.canonical(barcode)
    guard let digit = code.last,
      let url = Bundle.module.url(forResource: "off-it-\(digit)", withExtension: "tsv")
    else { return nil }

    let data = try Data(contentsOf: url, options: .mappedIfSafe)
    guard let match = data.range(of: Data("\n\(code)\t".utf8)) else { return nil }
    guard let headerEnd = data.firstIndex(of: 10) else { return nil }
    let end = data[match.upperBound...].firstIndex(of: 10) ?? data.endIndex
    let fields = String(decoding: data[..<headerEnd], as: UTF8.self).split(separator: "\t").dropFirst()
    let values = String(decoding: data[match.upperBound..<end], as: UTF8.self)
      .split(separator: "\t", omittingEmptySubsequences: false)
    var product: [String: Any] = ["code": code]
    var nutrients: [String: String] = [:]
    for (field, value) in zip(fields, values) where !value.isEmpty {
      if field.hasSuffix("_100g") {
        nutrients[String(field)] = String(value)
      } else {
        product[String(field)] = String(value)
      }
    }
    product["nutriments"] = nutrients
    return try OFFParser.parse(product)
  }
}
