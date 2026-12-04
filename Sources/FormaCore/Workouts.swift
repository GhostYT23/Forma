import Foundation

public struct Exercise: Codable, Equatable, Sendable, Identifiable {
  public var id: String
  public var name: String
  public var muscle: String
  public init(id: String = UUID().uuidString, name: String, muscle: String) {
    self.id = id
    self.name = name
    self.muscle = muscle
  }
  public static let library: [Exercise] = [
    ("Panca piana", "Petto"), ("Panca inclinata", "Petto"), ("Chest press", "Petto"),
    ("Croci ai cavi", "Petto"), ("Lat pulldown", "Schiena"), ("Rematore", "Schiena"),
    ("Pulley", "Schiena"), ("Trazioni", "Schiena"), ("Squat", "Quadricipiti"),
    ("Leg press", "Quadricipiti"), ("Leg extension", "Quadricipiti"),
    ("Romanian deadlift", "Femorali"), ("Leg curl", "Femorali"), ("Hip thrust", "Glutei"),
    ("Calf raise", "Polpacci"), ("Curl bicipiti", "Bicipiti"), ("Hammer curl", "Bicipiti"),
    ("Pushdown", "Tricipiti"), ("Estensioni tricipiti", "Tricipiti"), ("Alzate laterali", "Spalle"),
    ("Reverse pec deck", "Deltoidi posteriori"), ("Shoulder press", "Spalle"),
    ("Cable crunch", "Addome"), ("Serratus punch al cavo", "Dentato anteriore"),
  ].enumerated().map {
    Exercise(id: "exercise:\($0.offset)", name: $0.element.0, muscle: $0.element.1)
  }
}
public enum SetKind: String, Codable, CaseIterable, Sendable {
  case working = "Lavoro"
  case warmup = "Riscaldamento"
  case drop = "Drop set"
  case failure = "Cedimento"
}
public struct WorkoutSet: Codable, Equatable, Sendable, Identifiable {
  public var id = UUID()
  public var kg: Double = 0
  public var reps: Int = 8
  public var kind: SetKind = .working
  public var completed = false
  public var rir: Int?
  public init(kg: Double = 0, reps: Int = 8, completed: Bool = false) {
    self.kg = kg
    self.reps = reps
    self.completed = completed
  }
  public var volume: Double { completed && kind != .warmup ? max(0, kg) * Double(reps) : 0 }
  public var estimated1RM: Double? {
    guard completed, kind != .warmup, kg > 0, (1...10).contains(reps) else { return nil }
    return reps == 1 ? kg : kg * (1 + Double(reps) / 30)
  }
}
public struct WorkoutExercise: Codable, Equatable, Sendable, Identifiable {
  public var id = UUID()
  public var exercise: Exercise
  public var sets: [WorkoutSet]
  public var notes = ""
  public init(exercise: Exercise, sets: [WorkoutSet] = [WorkoutSet()]) {
    self.exercise = exercise
    self.sets = sets
  }
}
public struct Workout: Codable, Equatable, Sendable, Identifiable {
  public var id = UUID()
  public var name: String
  public var start = Date()
  public var end: Date?
  public var exercises: [WorkoutExercise] = []
  public var notes = ""
  public var restUntil: Date?
  public init(name: String) { self.name = name }
  /// The latest completed working set's session before this workout, per exercise.
  public func previousSets(in history: [Workout]) -> [String: WorkoutSet] {
    let requested = Set(exercises.map { $0.exercise.id })
    var found: [String: (Date, WorkoutSet)] = [:]
    for session in history {
      guard session.id != id, let end = session.end, end <= start, session.start < start else {
        continue
      }
      for item in session.exercises where requested.contains(item.exercise.id) {
        let key = item.exercise.id
        if let existing = found[key], existing.0 >= session.start { continue }
        if let set = item.sets.first(where: { $0.completed && $0.kind != .warmup }) {
          found[key] = (session.start, set)
        }
      }
    }
    return found.mapValues { $0.1 }
  }
  public var volume: Double { exercises.flatMap(\.sets).reduce(0) { $0 + $1.volume } }
  public var completedSets: Int { exercises.flatMap(\.sets).filter(\.completed).count }
}
public struct Routine: Codable, Equatable, Sendable, Identifiable {
  public var id = UUID()
  public var name: String
  public var exercises: [WorkoutExercise]
  public init(name: String, exercises: [WorkoutExercise]) {
    self.name = name
    self.exercises = exercises
  }
  public func start() -> Workout {
    var w = Workout(name: name)
    w.exercises = exercises.map { old in
      var e = old
      e.id = UUID()
      e.sets = old.sets.map { old in
        var s = old
        s.id = UUID()
        s.completed = false
        return s
      }
      return e
    }
    return w
  }
}
