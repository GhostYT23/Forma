import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public actor OpenFoodFacts: FoodProvider {
  private let session: URLSession
  private var nextSearch = Date.distantPast, nextProduct = Date.distantPast
  private var blockedUntil = Date.distantPast
  private var unavailableUntil = Date.distantPast
  private var searchCache: [String: (Date, [Food])] = [:]
  private var productCache: [String: (Date, Food)] = [:]
  private let agent: String
  public init(
    session: URLSession = .shared, userAgent: String = "Forma/0.1 (https://github.com/GhostYT23/Forma)"
  ) {
    self.session = session
    self.agent = userAgent
  }
  public func search(_ text: String, page: Int = 1) async throws -> [Food] {
    let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard query.count >= 2 else { return [] }
    let page = max(1, page)
    let key = "\(query.lowercased()):\(page)"
    if let (date, foods) = searchCache[key], Date().timeIntervalSince(date) < 3600 { return foods }
    try throttle(search: true)
    var c = URLComponents(string: "https://world.openfoodfacts.org/cgi/search.pl")!
    c.queryItems = [
      URLQueryItem(name: "search_terms", value: query),
      URLQueryItem(name: "search_simple", value: "1"),
      URLQueryItem(name: "action", value: "process"), URLQueryItem(name: "json", value: "1"),
      URLQueryItem(name: "page_size", value: "25"),
      URLQueryItem(name: "page", value: String(page)),
      URLQueryItem(name: "lc", value: "it"), URLQueryItem(name: "tagtype_0", value: "countries"),
      URLQueryItem(name: "tag_contains_0", value: "contains"),
      URLQueryItem(name: "tag_0", value: "italy"),
    ]
    let data = try await request(c.url!)
    let foods = try OFFParser.search(data)
    Self.trim(&searchCache, capacity: 48)
    searchCache[key] = (Date(), foods)
    return foods
  }
  public func product(barcode: String) async throws -> Food {
    let code = try Barcode.canonical(barcode)
    if let (date, food) = productCache[code], Date().timeIntervalSince(date) < 3600 { return food }
    try throttle(search: false)
    var url = URLComponents(string: "https://world.openfoodfacts.org/api/v3/product/\(code).json")!
    url.queryItems = [URLQueryItem(
      name: "fields",
      value: "code,product_name_it,product_name,generic_name,brands,nutriments,nutrition_data_per,allergens"
    )]
    let food = try OFFParser.product(await request(url.url!))
    Self.trim(&productCache, capacity: 96)
    productCache[code] = (Date(), food)
    return food
  }
  private static func trim<T>(_ cache: inout [String: (Date, T)], capacity: Int) {
    let cutoff = Date().addingTimeInterval(-3600)
    cache = cache.filter { $0.value.0 > cutoff }
    if cache.count >= capacity, let oldest = cache.min(by: { $0.value.0 < $1.value.0 })?.key {
      cache.removeValue(forKey: oldest)
    }
  }
  private func throttle(search: Bool) throws {
    let now = Date()
    if unavailableUntil > now {
      throw FormaError.unavailable("Open Food Facts è temporaneamente indisponibile.")
    }
    let next = max(blockedUntil, search ? nextSearch : nextProduct)
    guard now >= next else {
      throw FormaError.rateLimited(max(1, Int(ceil(next.timeIntervalSince(now)))))
    }
    // Conservative spacing: at most 9 searches/minute and 12 product lookups/minute.
    if search {
      nextSearch = now.addingTimeInterval(7)
    } else {
      nextProduct = now.addingTimeInterval(5)
    }
  }
  static func retryDelay(_ header: String?, now: Date = Date()) -> Int? {
    guard let header else { return nil }
    let text = header.trimmingCharacters(in: .whitespacesAndNewlines)
    if let seconds = Int(text), seconds >= 0 { return seconds }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
    guard let date = formatter.date(from: text) else { return nil }
    return max(0, Int(ceil(date.timeIntervalSince(now))))
  }
  private func request(_ url: URL) async throws -> Data {
    var req = URLRequest(url: url)
    req.timeoutInterval = 20
    req.setValue(agent, forHTTPHeaderField: "User-Agent")
    req.setValue("application/json", forHTTPHeaderField: "Accept")
    let (data, response) = try await session.data(for: req)
    try Task.checkCancellation()
    guard let http = response as? HTTPURLResponse else {
      throw FormaError.unavailable("Risposta del server non valida.")
    }
    if http.statusCode == 404 { throw FormaError.notFound }
    if http.statusCode == 503 {
      if let seconds = Self.retryDelay(http.value(forHTTPHeaderField: "Retry-After")) {
        unavailableUntil = Date().addingTimeInterval(Double(seconds))
      }
      throw FormaError.unavailable("Open Food Facts è temporaneamente indisponibile.")
    }
    if http.statusCode == 429 {
      let seconds = Self.retryDelay(http.value(forHTTPHeaderField: "Retry-After")) ?? 60
      blockedUntil = max(blockedUntil, Date().addingTimeInterval(Double(seconds)))
      throw FormaError.rateLimited(seconds)
    }
    guard (200...299).contains(http.statusCode) else {
      throw FormaError.unavailable(
        "Open Food Facts non disponibile (\(http.statusCode)). I dati locali restano disponibili.")
    }
    return data
  }
}
public enum OFFParser {
  public static func product(_ data: Data) throws -> Food {
    guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
      let product = root["product"] as? [String: Any]
    else { throw FormaError.notFound }
    return try parse(product)
  }
  public static func search(_ data: Data) throws -> [Food] {
    guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
      let products = root["products"] as? [[String: Any]]
    else { throw FormaError.unavailable("Formato dei risultati non riconosciuto.") }
    var result: [String: Food] = [:]
    for product in products { if let food = try? parse(product) { result[food.id] = food } }
    return result.values.sorted { $0.name < $1.name }
  }
  static func parse(_ p: [String: Any]) throws -> Food {
    let code = (p["code"] as? String) ?? (p["_id"] as? String) ?? ""
    let name =
      (p["product_name_it"] as? String).flatMap { $0.isEmpty ? nil : $0 }
      ?? (p["product_name"] as? String).flatMap { $0.isEmpty ? nil : $0 }
      ?? (p["generic_name"] as? String) ?? ""
    guard !code.isEmpty, !name.isEmpty else {
      throw FormaError.invalid("Prodotto senza nome o identificativo.")
    }
    let raw = p["nutriments"] as? [String: Any] ?? [:]
    func number(_ key: String) -> Double? {
      let n: Double?
      if let v = raw[key] as? NSNumber {
        n = v.doubleValue
      } else if let s = raw[key] as? String {
        n = NumericInput.parse(s)
      } else {
        n = nil
      }
      guard let n, n.isFinite, n >= 0 else { return nil }
      return n
    }
    var v = Nutrients()
    let simple: [(Nutrient, String)] = [
      (.energy, "energy-kcal"), (.protein, "proteins"), (.carbs, "carbohydrates"), (.fat, "fat"),
      (.fiber, "fiber"), (.sugar, "sugars"), (.saturated, "saturated-fat"),
      (.monoFat, "monounsaturated-fat"), (.polyFat, "polyunsaturated-fat"), (.salt, "salt"),
    ]
    for (n, key) in simple { v[n] = number(key + "_100g") }
    if v[.energy] == nil, let kj = number("energy-kj_100g") ?? number("energy_100g") {
      v[.energy] = kj / 4.184
    }
    // OFF normalized *_100g fields use grams for mass, regardless of the label entry unit.
    let minerals: [(Nutrient, String)] = [
      (.sodium, "sodium"), (.cholesterol, "cholesterol"), (.calcium, "calcium"), (.iron, "iron"),
      (.magnesium, "magnesium"), (.phosphorus, "phosphorus"), (.potassium, "potassium"),
      (.zinc, "zinc"), (.copper, "copper"), (.manganese, "manganese"), (.b1, "vitamin-b1"),
      (.b2, "vitamin-b2"), (.b3, "vitamin-pp"), (.b5, "pantothenic-acid"), (.b6, "vitamin-b6"),
      (.vitaminC, "vitamin-c"),
    ]
    for (n, key) in minerals { v[n] = number(key + "_100g").map { $0 * 1000 } }
    for (n, key) in [
      (Nutrient.b12, "vitamin-b12"), (.biotin, "biotin"), (.vitaminD, "vitamin-d"),
      (.selenium, "selenium"), (.iodine, "iodine"),
    ] { v[n] = number(key + "_100g").map { $0 * 1_000_000 } }
    // Generic vitamin A/E/K/folate OFF fields are not equated to USDA-specific chemical forms.
    let basis: FoodBasis = (p["nutrition_data_per"] as? String) == "100ml" ? .ml : .g
    let note =
      "Dati della comunità, da verificare sull’etichetta. Conferma se i valori sono per 100 g o 100 ml. Allergeni dichiarati: \((p["allergens"] as? String).flatMap{$0.isEmpty ? nil:$0} ?? "informazione non disponibile")."
    return Food(
      id: "off:" + code, name: name, originalName: (p["product_name"] as? String) ?? name,
      brand: p["brands"] as? String, barcode: code, category: "Prodotti confezionati",
      source: "Open Food Facts", sourceURL: "https://world.openfoodfacts.org/product/\(code)",
      license: "ODbL / DbCL", basis: basis, nutrients: v, updatedAt: Date(), note: note)
  }
}
