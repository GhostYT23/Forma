import Foundation

/// The existing on-disk record format. A nil previous state denotes first save.
public struct RecordChanges: Sendable {
  public private(set) var writes: [String: Data] = [:]
  public private(set) var removals: Set<String> = []

  public init(previous: AppState?, current: AppState) throws {
    let encoder = JSONEncoder()
    func header(_ state: AppState) -> AppState {
      var result = state
      result.entries = []
      result.workouts = []
      result.body = []
      result.cachedFoods = []
      return result
    }
    let metadata = header(current)
    if previous.map(header) != metadata { writes["metadata"] = try encoder.encode(metadata) }
    try compare(previous?.entries ?? [], current.entries, prefix: "diary", encoder: encoder)
    try compare(previous?.workouts ?? [], current.workouts, prefix: "workout", encoder: encoder)
    try compare(previous?.body ?? [], current.body, prefix: "body", encoder: encoder)
    try compare(previous?.cachedFoods ?? [], current.cachedFoods, prefix: "cache", encoder: encoder)
  }

  private mutating func compare<T: Identifiable & Equatable & Encodable>(
    _ previous: [T], _ current: [T], prefix: String, encoder: JSONEncoder
  ) throws {
    guard previous != current else { return }
    var old: [T.ID: T] = [:]
    for item in previous { old[item.id] = item }
    var seen: Set<T.ID> = []
    for item in current {
      guard seen.insert(item.id).inserted else {
        throw FormaError.invalid("Identificativo duplicato nell’archivio.")
      }
      if old.removeValue(forKey: item.id) != item {
        writes["\(prefix):\(item.id)"] = try encoder.encode(item)
      }
    }
    for id in old.keys { removals.insert("\(prefix):\(id)") }
  }
}
