import Foundation

/// A column as printed on the label. Values are converted only when the user imports the column.
public struct NutritionLabelColumn: Sendable {
  public let title: String
  public let basis: FoodBasis
  public let amount: Double
  public fileprivate(set) var nutrients = Nutrients()

  public func valueForFood(_ printedValue: Double) -> Double {
    printedValue * (basis == .portion ? 1 : 100 / amount)
  }
}

public enum NutritionLabelParser {
  // A portion can also declare its weight. Those two quantities describe one column.
  private static let header = regex(
    #"(?<![a-z0-9.,])(?:(?:per\s+|par\s+|/\s*)?(?:1\s+)?(?:porzione|portion|serving)\b(?:\s*\(\s*\d+(?:[.,]\d+)?\s*(?:g|ml)\s*\))?|(?:(?:per|par)\s*|/\s*)(\d+(?:[.,]\d+)?)\s*(ml|g)\b|(100)\s*(ml|g)\b)"#
  )
  private static let quantity = regex(#"(\d+(?:[.,]\d+)?)\s*(kcal|kj|mcg|[µμ]g|mg|g)\b"#)
  private static let names: [(Nutrient, String)] = [
    (.energy, "valore energetico|energia|energy"),
    (
      .saturated,
      "(?:di cui )?(?:acidi grassi saturi|grassi saturi|saturi)|(?:of which )?saturates|saturated fat"
    ),
    (.monoFat, "(?:di cui )?(?:acidi grassi )?monoinsaturi|monounsaturated fat"),
    (.polyFat, "(?:di cui )?(?:acidi grassi )?polinsaturi|polyunsaturated fat"),
    (.fat, "grassi(?: totali)?|total fat|fat"), (.carbs, "carboidrati|carbohydrates?"),
    (.sugar, "(?:di cui )?zuccheri|(?:of which )?sugars?"), (.fiber, "fibr[ae]|fib(?:re|er)"),
    (.protein, "proteine|proteins?"), (.salt, "sale|salt"), (.sodium, "sodio|sodium"),
    (.cholesterol, "colesterolo|cholesterol"),
    (.vitaminA, "vitamina a(?: \\(rae\\))?|vitamin a(?: \\(rae\\))?"),
    (.b1, "tiamina|thiamin[e]?|vitamina? b1"), (.b2, "riboflavina?|vitamina? b2"),
    (.b3, "niacina?|vitamina? b3"), (.b5, "acido pantotenico|pantothenic acid|vitamina? b5"),
    (.b6, "vitamina? b6"), (.biotin, "biotina?|vitamina? b7"),
    (.folate, "folati(?: totali)?|folate"), (.b12, "vitamina? b12"),
    (.vitaminC, "vitamina? c"), (.vitaminD, "vitamina? d"), (.vitaminE, "vitamina? e"),
    (.vitaminK, "vitamina? k1"), (.calcium, "calcio|calcium"), (.iron, "ferro|iron"),
    (.magnesium, "magnesio|magnesium"), (.phosphorus, "fosforo|phosphorus"),
    (.potassium, "potassio|potassium"), (.zinc, "zinco|zinc"), (.copper, "rame|copper"),
    (.manganese, "manganese"), (.selenium, "selenio|selenium"), (.iodine, "iodio|iodine"),
  ]
  private static let nutrientLabels = names.map {
    ($0.0, regex("^\\s*[-–•]?\\s*(?:" + $0.1 + ")\\b"))
  }

  private static func regex(_ pattern: String) -> NSRegularExpression {
    // All patterns are compile-time constants checked by parser tests.
    try! NSRegularExpression(pattern: pattern)
  }

  public static func columns(in text: String) -> [NutritionLabelColumn] {
    guard text.utf8.count <= 60_000 else { return [] }
    let lines = text.lowercased().components(separatedBy: .newlines)
    guard lines.count <= 500 else { return [] }
    var columns: [NutritionLabelColumn] = []
    var hasTable = false
    var energyContinues = false
    var seen: Set<Nutrient> = []
    var duplicate: Set<Nutrient> = []
    for line in lines where !line.trimmingCharacters(in: .whitespaces).isEmpty {
      let string = line as NSString
      let range = NSRange(location: 0, length: string.length)
      let label = nutrientLabels.lazy.compactMap { nutrient, expression in
        expression.firstMatch(in: line, range: range).map { (nutrient, NSMaxRange($0.range)) }
      }.first
      guard let (nutrient, end) = label ?? (energyContinues ? (.energy, 0) : nil) else {
        let references = header.matches(in: line, range: range)
        if hasTable && !references.isEmpty { break }  // A second table needs a separate photo.
        if !hasTable {
          for match in references {
            let title = string.substring(with: match.range)
            let group = match.range(at: 1).location != NSNotFound ? 1 : 3
            if match.range(at: group).location == NSNotFound {
              columns.append(NutritionLabelColumn(title: title, basis: .portion, amount: 1))
            } else {
              guard let amount = NumericInput.parse(string.substring(with: match.range(at: group))),
                amount > 0
              else { return [] }
              let basis: FoodBasis =
                string.substring(with: match.range(at: group + 1)) == "ml" ? .ml : .g
              columns.append(NutritionLabelColumn(title: title, basis: basis, amount: amount))
            }
          }
        }
        continue
      }
      hasTable = true
      guard !columns.isEmpty, columns.count <= 4 else { return [] }
      let tail = string.substring(from: end)
      let tailString = tail as NSString
      let tailRange = NSRange(location: 0, length: tailString.length)
      let matches = quantity.matches(in: tail, range: tailRange)
      energyContinues = false
      guard !matches.isEmpty else { continue }
      let residue = quantity.stringByReplacingMatches(in: tail, range: tailRange, withTemplate: "")
      // Reject bounds, RI percentages, an unmatched digit, fuzzy OCR, or an extra unit/column.
      guard residue.allSatisfy({ $0.isWhitespace || ":/|;()".contains($0) }) else { continue }
      var values: [Double] = []
      for match in matches {
        let unit = tailString.substring(with: match.range(at: 2))
        guard let raw = NumericInput.parse(tailString.substring(with: match.range(at: 1))) else {
          continue
        }
        if nutrient == .energy && unit == "kj" { continue }
        guard let factor = factor(from: unit, to: nutrient.unit.lowercased()) else {
          values.removeAll()
          break
        }
        values.append(raw * factor)
      }
      if nutrient == .energy && values.isEmpty && label != nil
        && matches.allSatisfy({ tailString.substring(with: $0.range(at: 2)) == "kj" })
      {
        energyContinues = true
      }
      guard values.count == columns.count else { continue }
      if !seen.insert(nutrient).inserted { duplicate.insert(nutrient) }
      for index in values.indices {
        columns[index].nutrients[nutrient] = duplicate.contains(nutrient) ? nil : values[index]
      }
    }
    return columns.filter { !$0.nutrients.values.isEmpty }
  }

  private static func factor(from source: String, to target: String) -> Double? {
    if source == "kcal" || target == "kcal" { return source == target ? 1 : nil }
    let grams = ["g": 1.0, "mg": 0.001, "µg": 0.000001, "μg": 0.000001, "mcg": 0.000001]
    guard let from = grams[source], let to = grams[target] else { return nil }
    return from / to
  }
}
