import Foundation

public protocol FoodProvider: Sendable {
  func search(_ text: String, page: Int) async throws -> [Food]
  func product(barcode: String) async throws -> Food
}
public actor Catalog {
  private var foods: [Food] = []
  private var inverted: [String: Set<Int>] = [:]
  private var vocabulary: [String] = []
  private var indexByID: [String: Int] = [:]
  private var aliasesByIndex: [Set<String>] = []
  private var names: [String] = []
  private var browseOrder: [Int] = []
  private static let stopWords: Set<String> = [
    "di", "del", "della", "il", "lo", "la", "le", "i", "gli",
  ]
  private static let chickenCuts = ["usda:171052", "usda:171077", "usda:171054", "usda:171477"]
  private struct Hit {
    let food: Food
    let order: Int
    let score: Int
    static func precedes(_ a: Self, _ b: Self) -> Bool {
      if a.order != b.order { return a.order < b.order }
      if a.score != b.score { return a.score > b.score }
      if a.food.name != b.food.name { return a.food.name < b.food.name }
      return a.food.id < b.food.id
    }
  }
  private static func baseScore(_ food: Food) -> Int {
    food.nutrients.values.count + (food.name != food.originalName ? 100 : 0)
  }
  public init() {}
  public func load() throws {
    guard foods.isEmpty else { return }
    guard let url = Bundle.module.url(forResource: "catalog", withExtension: "json") else {
      throw FormaError.unavailable("Catalogo mancante.")
    }
    foods = try JSONDecoder().decode([Food].self, from: Data(contentsOf: url))
    var normalizedAliases: [String: String] = [:]
    for (i, f) in foods.enumerated() {
      indexByID[f.id] = i
      let name = Self.normalize(f.name)
      names.append(name)
      let aliases = f.aliases.map { alias in
        // The bundled dictionary contains many identical, already normalized Italian aliases.
        if let cached = normalizedAliases[alias] { return cached }
        let normalized = Self.normalize(alias)
        normalizedAliases[alias] = normalized
        return normalized
      }
      aliasesByIndex.append(Set(aliases))
      let original = f.name == f.originalName ? "" : Self.normalize(f.originalName)
      let words = ([name, original] + aliases).joined(separator: " ").split(separator: " ")
      for word in Set(words) { inverted[String(word), default: []].insert(i) }
    }
    vocabulary = inverted.keys.sorted()
    let base = foods.map { Hit(food: $0, order: 0, score: Self.baseScore($0)) }
    browseOrder = foods.indices.sorted { Hit.precedes(base[$0], base[$1]) }
  }
  public var count: Int { foods.count }
  public static func normalize(_ s: String) -> String {
    s.folding(
      options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "it_IT")
    ).components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(
      separator: " ")
  }
  public func search(
    _ query: String, extras: [Food] = [], favorites: Set<String> = [], recent: [String] = [],
    allowedIDs: Set<String>? = nil, limit: Int = 80
  ) -> [Food] {
    guard limit > 0, !Task.isCancelled, allowedIDs?.isEmpty != true else { return [] }
    let normalized = Self.normalize(query)
    let tokens = normalized.split(separator: " ").map(String.init).filter {
      !Self.stopWords.contains($0)
    }
    let recentIDs = Set(recent)
    let staples = normalized == "pollo" ? Self.chickenCuts : []
    var hits: [Hit] = []
    func append(_ food: Food, name: String, indexedAliases: Set<String>? = nil) {
      var score = Self.baseScore(food)
      if !tokens.isEmpty {
        if name == normalized { score += 1600 }
        if name.hasPrefix(normalized) { score += 400 }
        let words = name.split(separator: " ")
        if tokens.allSatisfy({ words.contains(Substring($0)) }) { score += 240 }
        if indexedAliases?.contains(normalized)
          ?? food.aliases.contains(where: { Self.normalize($0) == normalized })
        {
          score += 55
        }
      }
      if favorites.contains(food.id) { score += 30 }
      if recentIDs.contains(food.id) { score += 20 }
      let exact = !normalized.isEmpty && name == normalized
      hits.append(
        Hit(food: food, order: exact ? -1 : staples.firstIndex(of: food.id) ?? .max, score: score))
    }
    var seen: Set<String> = []
    for food in extras {
      guard indexByID[food.id] == nil, allowedIDs?.contains(food.id) != false,
        seen.insert(food.id).inserted
      else { continue }
      let name = Self.normalize(food.name)
      if !tokens.isEmpty {
        let other = [food.brand ?? "", food.originalName, food.aliases.joined(separator: " ")]
        let text = name + " " + Self.normalize(other.joined(separator: " "))
        guard tokens.allSatisfy({ text.contains($0) }) else { continue }
      }
      append(food, name: name)
    }
    var candidates: Set<Int>
    if tokens.isEmpty {
      if let allowedIDs {
        candidates = Set(allowedIDs.compactMap { indexByID[$0] })
      } else if !normalized.isEmpty {
        // A stop-word-only query may still be an exact food name.
        candidates = Set(browseOrder)
      } else {
        // Only boosted foods can overtake the first page of the base order.
        candidates = Set(browseOrder.prefix(limit))
        candidates.formUnion(favorites.union(recentIDs).compactMap { indexByID[$0] })
      }
    } else {
      var matches: Set<Int>?
      for token in Set(tokens) {
        if Task.isCancelled { return [] }
        var found: Set<Int> = []
        var i = lowerBound(token)
        while i < vocabulary.count, vocabulary[i].hasPrefix(token) {
          if let ids = inverted[vocabulary[i]] { found.formUnion(ids) }
          i += 1
        }
        if found.isEmpty, token.count >= 5 {
          for word in vocabulary where Self.oneEditApart(word, token) {
            if let ids = inverted[word] { found.formUnion(ids) }
          }
        }
        if matches == nil { matches = found } else { matches?.formIntersection(found) }
        if matches?.isEmpty == true { break }
      }
      candidates = matches ?? []
    }
    for index in candidates {
      if Task.isCancelled { return [] }
      let food = foods[index]
      if allowedIDs?.contains(food.id) != false {
        append(food, name: names[index], indexedAliases: aliasesByIndex[index])
      }
    }
    return hits.sorted(by: Hit.precedes).prefix(limit).map(\.food)
  }
  private func lowerBound(_ token: String) -> Int {
    var low = 0
    var high = vocabulary.count
    while low < high {
      let mid = low + (high - low) / 2
      if vocabulary[mid] < token { low = mid + 1 } else { high = mid }
    }
    return low
  }
  private static func oneEditApart(_ a: String, _ b: String) -> Bool {
    let a = Array(a)
    let b = Array(b)
    guard abs(a.count - b.count) <= 1 else { return false }
    var i = 0
    var j = 0
    var e = 0
    while i < a.count && j < b.count {
      if a[i] == b[j] {
        i += 1
        j += 1
      } else {
        e += 1
        if e > 1 { return false }
        if a.count >= b.count { i += 1 }
        if b.count >= a.count { j += 1 }
      }
    }
    return e + (a.count - i) + (b.count - j) <= 1
  }
}
