import Foundation

public struct AppState: Codable, Equatable, Sendable {
  public var version = 1
  public var onboarded = false
  public var name = ""
  public var intent: NutritionIntent?
  public var goals = Goals()
  public var dayGoals: [String: Goals] = [:]
  public var meals = [
    Meal(name: "Colazione", icon: "sunrise.fill"), Meal(name: "Pranzo", icon: "sun.max.fill"),
    Meal(name: "Cena", icon: "moon.stars.fill"),
  ]
  public var entries: [DiaryEntry] = []
  public var customFoods: [Food] = []
  public var cachedFoods: [Food] = []
  public var favorites: Set<String> = []
  public var recipes: [Recipe] = []
  public var water: [WaterEntry] = []
  public var body: [BodyEntry] = []
  public var workouts: [Workout] = []
  public var routines: [Routine] = []
  public var exercises: [Exercise] = []
  public var completeDays: Set<String> = []
  public var theme = "system"
  public init() {}
  public func entries(on day: LocalDay) -> [DiaryEntry] { entries.filter { $0.day == day } }
  public func totals(on day: LocalDay) -> Nutrients { .sum(entries(on: day).map(\.total)) }
  public func goals(on day: LocalDay) -> Goals { dayGoals[day.rawValue] ?? goals }
  public mutating func removeMeal(_ id: UUID, movingTo other: UUID) throws {
    guard id != other, meals.contains(where: { $0.id == other }) else {
      throw FormaError.invalid("Scegli un altro pasto per conservare lo storico.")
    }
    for i in entries.indices where entries[i].mealID == id { entries[i].mealID = other }
    meals.removeAll { $0.id == id }
  }
  public mutating func cache(_ foods: [Food]) {
    var cache: [String: Food] = [:]
    (cachedFoods + foods).forEach { cache[$0.id] = $0 }
    let pinned = cache.values.filter { favorites.contains($0.id) }
    let others = cache.values.filter { !favorites.contains($0.id) }.sorted {
      ($0.updatedAt ?? .distantPast) > ($1.updatedAt ?? .distantPast)
    }.prefix(1000)
    cachedFoods = pinned + others
  }
  public mutating func copyDay(_ day: LocalDay, to target: LocalDay, mealID: UUID? = nil) {
    let copied = entries(on: day).filter { mealID == nil || $0.mealID == mealID }.map {
      $0.copied(to: target)
    }
    entries.append(contentsOf: copied)
  }
  public func validate() throws {
    guard version == 1 else { throw FormaError.futureSchema }
    try goals.validate()
    try dayGoals.values.forEach { try $0.validate() }
    guard !meals.isEmpty, meals.contains(where: { !$0.hidden }),
      Set(meals.map(\.id)).count == meals.count, Set(entries.map(\.id)).count == entries.count
    else { throw FormaError.invalid("Pasti mancanti o identificativi duplicati.") }
    let ids = Set(meals.map(\.id))
    for e in entries {
      guard ids.contains(e.mealID), e.total == (try e.food.nutrition(for: e.amount)) else {
        throw FormaError.invalid("Voce del diario non valida.")
      }
    }
    guard body.allSatisfy({ $0.kg.isFinite && $0.kg > 0 }),
      water.allSatisfy({ $0.ml.isFinite && $0.ml > 0 }),
      workouts.flatMap(\.exercises).flatMap(\.sets).allSatisfy({
        $0.kg.isFinite && $0.reps > 0 && ($0.rir == nil || (0...10).contains($0.rir!))
      })
    else { throw FormaError.invalid("Misurazione o serie non valida.") }
    for r in recipes { _ = try r.food() }
    for f in customFoods { _ = try f.nutrition(for: f.referenceAmount) }
  }
}
public protocol StateRepository: Sendable {
  func load() async throws -> AppState
  func save(_ state: AppState) async throws
}
public actor JSONStateRepository: StateRepository {
  private let url: URL
  public init(url: URL) { self.url = url }
  public func load() throws -> AppState {
    guard FileManager.default.fileExists(atPath: url.path) else { return AppState() }
    let data = try Data(contentsOf: url)
    guard try JSONDecoder().decode(Header.self, from: data).version == 1 else {
      throw FormaError.futureSchema
    }
    let s = try JSONDecoder().decode(AppState.self, from: data)
    try s.validate()
    return s
  }
  public func save(_ s: AppState) throws {
    try s.validate()
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try JSONEncoder().encode(s).write(to: url, options: .atomic)
  }
  private struct Header: Decodable { let version: Int }
}
public enum NumericInput {
  public static func parse(_ s: String) -> Double? {
    guard
      let v = Double(
        s.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")),
      v.isFinite
    else { return nil }
    return v
  }
}
public enum Barcode {
  /// An eight-digit UPC-E symbol is distinct from an eight-digit EAN. Expand only
  /// when the scanner reports UPC-E, then validate the resulting UPC-A check digit.
  public static func expandedUPCE(_ payload: String) throws -> String {
    let digits = Array(payload)
    guard digits.count == 8, payload.utf8.allSatisfy({ (48...57).contains($0) }),
      digits[0] == "0" || digits[0] == "1"
    else { throw FormaError.invalid("Codice UPC-E non valido.") }
    let body: String
    switch digits[6] {
    case "0", "1", "2":
      body = String(digits[0...2]) + String(digits[6]) + "0000" + String(digits[3...5])
    case "3":
      body = String(digits[0...3]) + "00000" + String(digits[4...5])
    case "4":
      body = String(digits[0...4]) + "00000" + String(digits[5])
    default:
      body = String(digits[0...5]) + "0000" + String(digits[6])
    }
    return try canonical(body + String(digits[7]))
  }

  public static func canonical(_ input: String) throws -> String {
    let s = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard [8, 12, 13].contains(s.count), s.utf8.allSatisfy({ (48...57).contains($0) }) else {
      throw FormaError.invalid("Inserisci un EAN-8, UPC-A o EAN-13 valido.")
    }
    let d = s.utf8.map { Int($0 - 48) }
    let sum = d.dropLast().reversed().enumerated().reduce(0) {
      $0 + $1.element * ($1.offset.isMultiple(of: 2) ? 3 : 1)
    }
    guard (10 - sum % 10) % 10 == d.last! else {
      throw FormaError.invalid("Cifra di controllo del barcode non valida.")
    }
    return s.count == 12 ? "0" + s : s
  }
}
public struct NutrientCoverage: Sendable {
  public var total: Double?
  public var knownEntries: Int
  public var entries: Int
  public var ratio: Double { entries == 0 ? 0 : Double(knownEntries) / Double(entries) }
  public init(_ entries: [DiaryEntry], nutrient: Nutrient) {
    self.entries = entries.count
    knownEntries = 0
    total = nil
    for entry in entries {
      guard let value = entry.total[nutrient] else { continue }
      total = (total ?? 0) + value
      if !entry.total.partial.contains(nutrient.rawValue) { knownEntries += 1 }
    }
  }
}
public enum IntakeStatus: String, Sendable {
  case insufficient = "Dati insufficienti"
  case noReference = "Riferimento non configurato"
  case below = "Apporto registrato sotto il riferimento"
  case reaches = "Apporto registrato al riferimento"
}
public struct IntakeAssessment: Sendable {
  public var status: IntakeStatus
  public var average: Double?
  public var coverage: Double
  public static func assess(
    state: AppState, days: [LocalDay], nutrient: Nutrient, reference: Double?
  ) -> Self {
    let period = DiaryPeriod(state: state, days: days)
    return period.assessment(for: nutrient, reference: reference)
  }
  fileprivate static func assess(
    _ c: NutrientCoverage, days: Int, complete: Bool, reference: Double?
  ) -> Self {
    let avg = c.total.map { $0 / Double(max(1, days)) }
    guard let ref = reference, ref.isFinite, ref > 0 else {
      return Self(status: .noReference, average: avg, coverage: c.ratio)
    }
    // Conservative product heuristic: complete diary and nutrient coverage for all requested days.
    guard days >= 7, complete, c.ratio == 1, let avg
    else { return Self(status: .insufficient, average: avg, coverage: c.ratio) }
    return Self(status: avg < ref ? .below : .reaches, average: avg, coverage: c.ratio)
  }
}

/// Shared by every nutrient row for the same selected period.
public struct DiaryPeriod: Sendable {
  public let entries: [DiaryEntry]
  private let days: Int
  private let complete: Bool
  public init(state: AppState, days: [LocalDay]) {
    let selected = Set(days)
    self.days = selected.count
    entries = state.entries.filter { selected.contains($0.day) }
    let logged = Set(entries.map(\.day))
    complete =
      selected == logged && selected.allSatisfy { state.completeDays.contains($0.rawValue) }
  }
  public func assessment(for nutrient: Nutrient, reference: Double?) -> IntakeAssessment {
    assessment(coverage: NutrientCoverage(entries, nutrient: nutrient), reference: reference)
  }
  public func assessment(coverage: NutrientCoverage, reference: Double?) -> IntakeAssessment {
    IntakeAssessment.assess(coverage, days: days, complete: complete, reference: reference)
  }
  public func topSources(for nutrient: Nutrient) -> [DiaryEntry] {
    var top: [(entry: DiaryEntry, value: Double)] = []
    for entry in entries {
      guard let value = entry.total[nutrient] else { continue }
      let index = top.firstIndex { $0.value < value } ?? top.count
      if index < 3 {
        top.insert((entry, value), at: index)
        if top.count > 3 { top.removeLast() }
      }
    }
    return top.map(\.entry)
  }
}
