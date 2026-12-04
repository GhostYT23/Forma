import FormaCore
import Foundation
import SwiftData

@Model final class StoredRecord {
  @Attribute(.unique) var key: String
  var payload: Data
  init(key: String, payload: Data) {
    self.key = key
    self.payload = payload
  }
}
enum FormaSchemaV1: VersionedSchema {
  static var versionIdentifier: Schema.Version { .init(1, 0, 0) }
  static var models: [any PersistentModel.Type] { [StoredRecord.self] }
}
enum FormaMigrationPlan: SchemaMigrationPlan {
  static var schemas: [any VersionedSchema.Type] { [FormaSchemaV1.self] }
  static var stages: [MigrationStage] { [] }
}
@ModelActor actor SwiftDataRepository: StateRepository {
  private var baseline: AppState?
  private var rows: [String: StoredRecord] = [:]
  private var loaded = false

  func load() throws -> AppState {
    let records = try modelContext.fetch(FetchDescriptor<StoredRecord>())
    guard !records.isEmpty else {
      rows = [:]
      baseline = nil
      loaded = true
      return AppState()
    }
    guard let header = records.first(where: { $0.key == "metadata" }) else {
      throw FormaError.unavailable("Archivio incompleto. Non verrà sovrascritto.")
    }
    let decoder = JSONDecoder()
    guard try decoder.decode(Header.self, from: header.payload).version == 1 else {
      throw FormaError.futureSchema
    }
    var state = try decoder.decode(AppState.self, from: header.payload)
    for row in records where row.key != "metadata" {
      switch row.key.split(separator: ":").first {
      case "diary": state.entries.append(try decoder.decode(DiaryEntry.self, from: row.payload))
      case "workout": state.workouts.append(try decoder.decode(Workout.self, from: row.payload))
      case "body": state.body.append(try decoder.decode(BodyEntry.self, from: row.payload))
      case "cache": state.cachedFoods.append(try decoder.decode(Food.self, from: row.payload))
      default: throw FormaError.unavailable("Archivio con record non riconosciuti. Aggiorna l’app.")
      }
    }
    state.entries.sort { $0.createdAt < $1.createdAt }
    state.workouts.sort { $0.start < $1.start }
    state.body.sort { $0.date < $1.date }
    try state.validate()
    let indexed = Dictionary(grouping: records, by: \.key)
    guard indexed.values.allSatisfy({ $0.count == 1 }) else {
      throw FormaError.invalid("Chiavi duplicate nell’archivio.")
    }
    rows = indexed.compactMapValues(\.first)
    baseline = state
    loaded = true
    return state
  }
  func save(_ state: AppState) throws {
    if !loaded { _ = try load() }
    try state.validate()
    let changes = try RecordChanges(previous: baseline, current: state)
    guard !changes.writes.isEmpty || !changes.removals.isEmpty else { return }
    var inserted: [String: StoredRecord] = [:]
    do {
      for key in changes.removals {
        if let row = rows[key] { modelContext.delete(row) }
      }
      for (key, payload) in changes.writes {
        if let row = rows[key] {
          row.payload = payload
        } else {
          let row = StoredRecord(key: key, payload: payload)
          modelContext.insert(row)
          inserted[key] = row
        }
      }
      try modelContext.save()
      for key in changes.removals { rows.removeValue(forKey: key) }
      rows.merge(inserted) { _, new in new }
      baseline = state
    } catch {
      modelContext.rollback()
      throw error
    }
  }
  private struct Header: Decodable { let version: Int }
}
