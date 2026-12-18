import FormaCore
import Observation
import SwiftData
import SwiftUI

@MainActor @Observable final class Store {
  private(set) var state = AppState()
  @ObservationIgnored private var starting = false
  var ready = false
  var saving = false
  var presentingPlan = false
  var error: String?
  var startupError: String?
  private(set) var revision: UInt = 0
  @ObservationIgnored private var cachedExtras: [Food]?
  var catalogCount = 0
  var date = Date()
  var deleted: [DiaryEntry] = []
#if !FORMA_PERSONALE
  let cloudSync = CloudSync()
#endif
  let catalog = Catalog()
  let provider = OpenFoodFacts()
  private var repository: (any StateRepository)?
  var day: LocalDay { LocalDay(date) }
  var goals: Goals { state.goals(on: day) }
#if !FORMA_PERSONALE
  func refreshWidget() {
    WidgetSnapshotPublisher.publish(state)
  }

#endif
  func start() async {
    guard !ready && !starting else { return }
    starting = true
    defer { starting = false }
    startupError = nil
    do {
      let base = URL.applicationSupportDirectory.appending(
        path: "Forma", directoryHint: .isDirectory)
      try FileManager.default.createDirectory(
        at: base, withIntermediateDirectories: true,
        attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
      var file = base.appending(path: "Forma.store")
      #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--uitesting") {
          file = base.appending(path: "UITests.store")
        }
        if ProcessInfo.processInfo.arguments.contains("--uitesting")
          && ProcessInfo.processInfo.arguments.contains("--reset-uitests")
        {
          for suffix in ["", "-shm", "-wal"] {
            let url = URL(fileURLWithPath: file.path + suffix)
            if FileManager.default.fileExists(atPath: url.path) {
              try FileManager.default.removeItem(at: url)
            }
          }
        }
      #endif
      let schema = Schema(versionedSchema: FormaSchemaV1.self)
      let config = ModelConfiguration(schema: schema, url: file, cloudKitDatabase: .none)
      let container = try ModelContainer(
        for: schema, migrationPlan: FormaMigrationPlan.self, configurations: [config])
      let repo = SwiftDataRepository(modelContainer: container)
      async let loaded = repo.load()
      try await catalog.load()
      state = try await loaded
      repository = repo
      catalogCount = await catalog.count
      ready = true
#if !FORMA_PERSONALE
      refreshWidget()
      cloudSync.request(self)
#endif
    } catch { startupError = error.localizedDescription }
  }
  @discardableResult func update(_ change: (inout AppState) throws -> Void) async -> Bool {
    guard let repository else {
      error = "Archivio non pronto."
      return false
    }
    guard !saving else {
      error = "Salvataggio in corso. Riprova tra un istante."
      return false
    }
    saving = true
    defer { saving = false }
    do {
      var copy = state
      try change(&copy)
      try await repository.save(copy)
      state = copy
      cachedExtras = nil
      revision &+= 1
#if !FORMA_PERSONALE
      refreshWidget()
      cloudSync.request(self)
#endif
      return true
    } catch {
      self.error = error.localizedDescription
      return false
    }
  }
  @discardableResult func remove(_ entries: [DiaryEntry]) async -> Bool {
    let ids = Set(entries.map(\.id))
    let originals = state.entries.filter { ids.contains($0.id) }
    guard await update({ $0.entries.removeAll { ids.contains($0.id) } }) else { return false }
    deleted = originals
    return true
  }
  func undo() async {
    let items = deleted
    if await update({ $0.entries.append(contentsOf: items) }) { deleted = [] }
  }
  func add(_ food: Food, amount: Double, meal: UUID, date: Date) async -> Bool {
    do {
      let entry = try DiaryEntry(day: LocalDay(date), mealID: meal, food: food, amount: amount)
      return await update {
        $0.entries.append(entry)
        if food.source == "Open Food Facts" { $0.cache([food]) }
      }
    } catch {
      self.error = error.localizedDescription
      return false
    }
  }
  var extras: [Food] {
    if let cachedExtras { return cachedExtras }
    var values = state.customFoods + state.cachedFoods + state.recipes.compactMap { try? $0.food() }
    var seen = Set(values.map(\.id))
    var missingFavorites = state.favorites.filter { !$0.hasPrefix("usda:") }.subtracting(seen)
    for (position, entry) in state.entries.reversed().enumerated() {
      if position >= 200 && missingFavorites.isEmpty { break }
      let food = entry.food
      let pinned = missingFavorites.remove(food.id) != nil
      if (position < 200 || pinned) && seen.insert(food.id).inserted { values.append(food) }
    }
    cachedExtras = values
    return values
  }
  func localSearch(_ q: String, mode: String = "Tutti") async -> [Food] {
    let ids: Set<String>?
    switch mode {
    case "Preferiti": ids = state.favorites
    case "Recenti": ids = Set(state.entries.suffix(100).map { $0.food.id })
    case "Ricette": ids = Set(state.recipes.map { "recipe:\($0.id)" })
    default: ids = nil
    }
    if mode == "Recenti", Catalog.normalize(q).isEmpty {
      let results = await catalog.search(
        "", extras: extras, allowedIDs: ids, limit: ids?.count ?? 0)
      var remaining = Dictionary(uniqueKeysWithValues: results.map { ($0.id, $0) })
      return Array(
        state.entries.suffix(100).reversed().compactMap {
          remaining.removeValue(forKey: $0.food.id)
        }.prefix(80))
    }
    return await catalog.search(
      q, extras: extras, favorites: state.favorites,
      recent: state.entries.suffix(50).map { $0.food.id }, allowedIDs: ids)
  }
  func lookup(_ code: String) async throws -> Food {
    let canonical = try Barcode.canonical(code)
    if let f = (state.customFoods + state.cachedFoods).first(where: { f in
      guard let b = f.barcode else { return false }
      return (try? Barcode.canonical(b)) == canonical
    }) {
      return f
    }
    let bundled = try await catalog.commercialProduct(barcode: canonical)
    if let bundled, !bundled.nutrients.values.isEmpty { return bundled }
    do {
      return try await provider.product(barcode: canonical)
    } catch {
      try Task.checkCancellation()
      if let bundled { return bundled }
      throw error
    }
  }
}
