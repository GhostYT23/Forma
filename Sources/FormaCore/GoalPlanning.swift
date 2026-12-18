import Foundation

public enum NutritionIntent: String, Codable, Sendable, CaseIterable {
  case maintain, lose, gain

  public var title: String {
    switch self {
    case .maintain: "Mantenere il peso"
    case .lose: "Ridurre il peso"
    case .gain: "Aumentare il peso"
    }
  }

  public var distribution: MacroSplit {
    switch self {
    case .maintain: .balanced
    case .lose: .protein
    case .gain: .carbs
    }
  }

  var adjustment: Double {
    switch self {
    case .maintain: 1
    case .lose: 0.90
    case .gain: 1.05
    }
  }
}

public enum MacroSplit: String, Sendable, CaseIterable {
  case balanced, protein, carbs

  public var percentages: (protein: Int, carbs: Int, fat: Int) {
    switch self {
    case .balanced: (20, 50, 30)
    case .protein: (25, 45, 30)
    case .carbs: (20, 55, 25)
    }
  }

  public func applying(to goals: Goals) throws -> Goals {
    let parts = percentages
    var g = goals
    g.protein = (g.energy * Double(parts.protein) / 400).rounded()
    g.carbs = (g.energy * Double(parts.carbs) / 400).rounded()
    g.fat = (g.energy * Double(parts.fat) / 900).rounded()
    try g.validate()
    return g
  }
}

/// Calculator inputs are deliberately transient. Only the confirmed targets and intent persist.
public enum GoalPlanner {
  public enum Coefficient: Sendable { case female, male }
  public enum Activity: String, Sendable, CaseIterable {
    case low, light, moderate, high

    var factor: Double {
      switch self {
      case .low: 1.2
      case .light: 1.375
      case .moderate: 1.55
      case .high: 1.725
      }
    }
  }

  public struct Estimate: Hashable, Sendable {
    public let maintenance: Double
    public let targets: Goals
  }

  public static func estimate(
    age: Int, heightCM: Double, weightKG: Double, coefficient: Coefficient, activity: Activity,
    intent: NutritionIntent, preserving current: Goals
  ) throws -> Estimate {
    guard (19...78).contains(age) else {
      throw FormaError.invalid("La stima è disponibile dai 19 ai 78 anni. Usa gli obiettivi concordati con un professionista.")
    }
    guard (120...230).contains(heightCM), (35...250).contains(weightKG) else {
      throw FormaError.invalid("Controlla altezza in centimetri e peso in chilogrammi.")
    }
    let bmi = weightKG / pow(heightCM / 100, 2)
    guard (18.5..<40).contains(bmi), intent != .lose || bmi >= 20, intent != .gain || bmi < 30 else {
      throw FormaError.invalid("Con questi dati e questo obiettivo la stima automatica è poco indicata. Chiedi un piano personalizzato a un professionista.")
    }
    // Mifflin–St Jeor estimates resting energy only. Activity and adjustments are app heuristics.
    let rest = 10 * weightKG + 6.25 * heightCM - 5 * Double(age) + (coefficient == .male ? 5 : -161)
    let maintenance = rest * activity.factor
    var goals = current
    goals.energy = (maintenance * intent.adjustment / 10).rounded() * 10
    guard goals.energy >= max(rest, 1500), goals.energy <= 4500 else {
      throw FormaError.invalid("La stima è fuori dall’intervallo previsto da Forma. Usa il piano concordato con un professionista.")
    }
    return Estimate(maintenance: maintenance.rounded(),
                    targets: try intent.distribution.applying(to: goals))
  }
}

extension AppState {
  public mutating func confirmPlan(name: String, intent: NutritionIntent?, targets: Goals) throws {
    var next = targets
    next.customNutrients = goals.customNutrients
    try next.validate()
    self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    self.intent = intent
    goals = next
    onboarded = true
  }
}
