import Foundation

public enum FormaError: LocalizedError, Equatable, Sendable {
  case invalid(String)
  case unavailable(String)
  case notFound
  case rateLimited(Int)
  case futureSchema
  public var errorDescription: String? {
    switch self {
    case .invalid(let m), .unavailable(let m): m
    case .notFound: "Prodotto non trovato. Puoi inserire i valori dalla confezione."
    case .rateLimited(let s): "Troppe richieste. Riprova tra \(s) secondi."
    case .futureSchema: "Dati di una versione più recente. Nessun dato è stato modificato."
    }
  }
}
public enum Nutrient: String, CaseIterable, Codable, Sendable, Identifiable {
  case energy, protein, carbs, fat, fiber, sugar, saturated, monoFat, polyFat, salt, sodium,
    cholesterol
  case vitaminA, b1, b2, b3, b5, b6, biotin, folate, b12, vitaminC, vitaminD, vitaminE, vitaminK
  case calcium, iron, magnesium, phosphorus, potassium, zinc, copper, manganese, selenium, iodine
  public var id: String { rawValue }
  public var unit: String {
    switch self {
    case .energy: "kcal"
    case .protein, .carbs, .fat, .fiber, .sugar, .saturated, .monoFat, .polyFat, .salt: "g"
    case .vitaminA, .biotin, .folate, .b12, .vitaminD, .vitaminK, .selenium, .iodine: "µg"
    default: "mg"
    }
  }
  public var title: String {
    switch self {
    case .energy: "Energia"
    case .protein: "Proteine"
    case .carbs: "Carboidrati"
    case .fat: "Grassi"
    case .fiber: "Fibre"
    case .sugar: "Zuccheri"
    case .saturated: "Grassi saturi"
    case .monoFat: "Monoinsaturi"
    case .polyFat: "Polinsaturi"
    case .salt: "Sale"
    case .sodium: "Sodio"
    case .cholesterol: "Colesterolo"
    case .vitaminA: "Vitamina A (RAE)"
    case .b1: "Vitamina B1"
    case .b2: "Vitamina B2"
    case .b3: "Niacina"
    case .b5: "Acido pantotenico"
    case .b6: "Vitamina B6"
    case .biotin: "Biotina"
    case .folate: "Folati totali"
    case .b12: "Vitamina B12"
    case .vitaminC: "Vitamina C"
    case .vitaminD: "Vitamina D"
    case .vitaminE: "Vitamina E (α-tocoferolo)"
    case .vitaminK: "Vitamina K1"
    case .calcium: "Calcio"
    case .iron: "Ferro"
    case .magnesium: "Magnesio"
    case .phosphorus: "Fosforo"
    case .potassium: "Potassio"
    case .zinc: "Zinco"
    case .copper: "Rame"
    case .manganese: "Manganese"
    case .selenium: "Selenio"
    case .iodine: "Iodio"
    }
  }
}
/// Canonical units are Nutrient.unit. Absent keys mean unknown, never zero.
public struct Nutrients: Codable, Equatable, Sendable {
  public var values: [String: Double]
  public var partial: Set<String>
  public init(_ values: [String: Double] = [:], partial: Set<String> = []) {
    self.values = values
    self.partial = partial
  }
  public subscript(_ n: Nutrient) -> Double? {
    get { values[n.rawValue] }
    set { values[n.rawValue] = newValue }
  }
  public func scaled(by factor: Double) throws -> Self {
    guard factor.isFinite, factor >= 0 else { throw FormaError.invalid("Quantità non valida.") }
    let v = values.mapValues { $0 * factor }
    guard v.values.allSatisfy({ $0.isFinite && $0 >= 0 }) else {
      throw FormaError.invalid("Valori nutrizionali non validi.")
    }
    return Self(v, partial: partial)
  }
  public static func sum(_ items: [Self]) -> Self {
    var result = Self()
    for n in Nutrient.allCases {
      let known = items.compactMap { $0[n] }
      if !known.isEmpty { result[n] = known.reduce(0, +) }
      if known.count < items.count || items.contains(where: { $0.partial.contains(n.rawValue) }) {
        result.partial.insert(n.rawValue)
      }
    }
    return result
  }
}
public enum FoodBasis: String, Codable, Sendable { case g, ml, portion }
public struct Portion: Codable, Equatable, Sendable, Identifiable {
  public var id: String
  public var name: String
  public var amount: Double
  public init(id: String, name: String, amount: Double) {
    self.id = id
    self.name = name
    self.amount = amount
  }
}
public struct Food: Codable, Equatable, Sendable, Identifiable {
  public var id: String
  public var name: String
  public var originalName: String
  public var aliases: [String]
  public var brand: String?
  public var barcode: String?
  public var category: String
  public var source: String
  public var sourceURL: String
  public var license: String
  public var basis: FoodBasis
  public var referenceAmount: Double
  public var nutrients: Nutrients
  public var portions: [Portion]
  public var updatedAt: Date?
  public var note: String?
  public init(
    id: String = UUID().uuidString, name: String, originalName: String = "", aliases: [String] = [],
    brand: String? = nil, barcode: String? = nil, category: String = "Personali",
    source: String = "Utente", sourceURL: String = "", license: String = "Dati personali",
    basis: FoodBasis = .g, referenceAmount: Double = 100, nutrients: Nutrients,
    portions: [Portion] = [], updatedAt: Date? = nil, note: String? = nil
  ) {
    self.id = id
    self.name = name
    self.originalName = originalName
    self.aliases = aliases
    self.brand = brand
    self.barcode = barcode
    self.category = category
    self.source = source
    self.sourceURL = sourceURL
    self.license = license
    self.basis = basis
    self.referenceAmount = referenceAmount
    self.nutrients = nutrients
    self.portions = portions
    self.updatedAt = updatedAt
    self.note = note
  }
  public func nutrition(for amount: Double) throws -> Nutrients {
    guard referenceAmount.isFinite, referenceAmount > 0, amount.isFinite, amount > 0 else {
      throw FormaError.invalid("Inserisci una quantità maggiore di zero.")
    }
    return try nutrients.scaled(by: amount / referenceAmount)
  }
}
public struct LocalDay: RawRepresentable, Codable, Hashable, Comparable, Sendable {
  public var rawValue: String
  public init(rawValue: String) { self.rawValue = rawValue }
  public init(_ date: Date, timeZone: TimeZone = .current) {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = timeZone
    let v = c.dateComponents([.year, .month, .day], from: date)
    rawValue = String(format: "%04d-%02d-%02d", v.year!, v.month!, v.day!)
  }
  public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}
public struct Meal: Codable, Equatable, Identifiable, Sendable {
  public var id: UUID
  public var name: String
  public var icon: String
  public var hidden: Bool
  public init(id: UUID = UUID(), name: String, icon: String = "fork.knife", hidden: Bool = false) {
    self.id = id
    self.name = name
    self.icon = icon
    self.hidden = hidden
  }
}
public struct DiaryEntry: Codable, Equatable, Identifiable, Sendable {
  public var id: UUID
  public var day: LocalDay
  public var mealID: UUID
  public var food: Food
  public var amount: Double
  public var total: Nutrients
  public var createdAt: Date
  public init(id: UUID = UUID(), day: LocalDay, mealID: UUID, food: Food, amount: Double) throws {
    self.id = id
    self.day = day
    self.mealID = mealID
    self.food = food
    self.amount = amount
    self.total = try food.nutrition(for: amount)
    self.createdAt = Date()
  }
  public mutating func setAmount(_ value: Double) throws {
    total = try food.nutrition(for: value)
    amount = value
  }
  public func copied(to day: LocalDay, mealID: UUID? = nil) -> Self {
    var v = self
    v.id = UUID()
    v.day = day
    v.mealID = mealID ?? self.mealID
    v.createdAt = Date()
    return v
  }
}
public struct Goals: Codable, Equatable, Sendable {
  public var energy: Double = 2200
  public var protein: Double = 150
  public var carbs: Double = 250
  public var fat: Double = 65
  public var fiber: Double = 25
  public var water: Double = 2000
  public var customNutrients: [String: Double] = [:]
  public init() {}
  public func target(_ n: Nutrient) -> Double? {
    switch n {
    case .energy: energy
    case .protein: protein
    case .carbs: carbs
    case .fat: fat
    case .fiber: fiber
    default: customNutrients[n.rawValue]
    }
  }
  public var macroEnergy: Double { protein * 4 + carbs * 4 + fat * 9 }
  public func validate() throws {
    guard [energy, protein, carbs, fat, fiber, water].allSatisfy({ $0.isFinite && $0 > 0 }),
      customNutrients.values.allSatisfy({ $0.isFinite && $0 > 0 })
    else { throw FormaError.invalid("Gli obiettivi devono essere maggiori di zero.") }
  }
}
public struct WaterEntry: Codable, Equatable, Identifiable, Sendable {
  public var id = UUID()
  public var day: LocalDay
  public var ml: Double
  public init(day: LocalDay, ml: Double) {
    self.day = day
    self.ml = ml
  }
}
public struct BodyEntry: Codable, Equatable, Identifiable, Sendable {
  public var id = UUID()
  public var date: Date
  public var kg: Double
  public init(date: Date, kg: Double) {
    self.date = date
    self.kg = kg
  }
}
public struct RecipeIngredient: Codable, Equatable, Identifiable, Sendable {
  public var id = UUID()
  public var food: Food
  public var amount: Double
  public init(food: Food, amount: Double) {
    self.food = food
    self.amount = amount
  }
}
public struct Recipe: Codable, Equatable, Identifiable, Sendable {
  public var id = UUID()
  public var name: String
  public var ingredients: [RecipeIngredient]
  public var servings: Double
  public var yieldGrams: Double?
  public init(
    name: String, ingredients: [RecipeIngredient], servings: Double, yieldGrams: Double? = nil
  ) {
    self.name = name
    self.ingredients = ingredients
    self.servings = servings
    self.yieldGrams = yieldGrams
  }
  public func food() throws -> Food {
    guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !ingredients.isEmpty,
      servings.isFinite, servings > 0
    else { throw FormaError.invalid("Completa nome, ingredienti e porzioni.") }
    let sum = Nutrients.sum(try ingredients.map { try $0.food.nutrition(for: $0.amount) })
    if let grams = yieldGrams {
      guard grams.isFinite, grams > 0 else { throw FormaError.invalid("Resa finale non valida.") }
      return Food(
        id: "recipe:\(id)", name: name, category: "Ricette", source: "Ricetta personale",
        nutrients: try sum.scaled(by: 100 / grams),
        portions: [Portion(id: "serving", name: "Porzione", amount: grams / servings)],
        note: "Somma degli ingredienti; nessuna stima delle perdite di cottura.")
    }
    return Food(
      id: "recipe:\(id)", name: name, category: "Ricette", source: "Ricetta personale",
      basis: .portion, referenceAmount: 1, nutrients: try sum.scaled(by: 1 / servings))
  }
}
