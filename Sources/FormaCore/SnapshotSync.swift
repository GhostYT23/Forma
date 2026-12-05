import Foundation

/// A snapshot is replaced only if the other copy still matches the last successful exchange.
public enum SnapshotDecision: Equatable, Sendable {
  case current, upload, download, conflict

  public static func compare(local: AppState, remote: AppState?, baseline: AppState?) -> Self {
    guard let server = remote else {
      if baseline != nil { return .conflict }
      return local.onboarded ? .upload : .current
    }
    let local = normalized(local)
    let remote = normalized(server)
    if local == remote { return .current }
    guard let baseline else {
      var fresh = AppState()
      if fresh.meals.count == local.meals.count {
        for i in fresh.meals.indices { fresh.meals[i].id = local.meals[i].id }
      }
      return fresh == local ? .download : .conflict
    }
    let common = normalized(baseline)
    if common == local { return .download }
    if common == remote { return .upload }
    return .conflict
  }

  // SwiftData reloads these independently stored rows without a stable fetch order.
  // Sort copies for comparison only; never reorder the actual user archive.
  private static func normalized(_ state: AppState) -> AppState {
    var copy = state
    copy.entries.sort { $0.id.uuidString < $1.id.uuidString }
    copy.workouts.sort { $0.id.uuidString < $1.id.uuidString }
    copy.body.sort { $0.id.uuidString < $1.id.uuidString }
    copy.cachedFoods.sort { $0.id < $1.id }
    return copy
  }
}
