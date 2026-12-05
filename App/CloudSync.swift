import CloudKit
import FormaCore
import SwiftUI

@MainActor @Observable final class CloudSync {
  struct Conflict {
    let revision: UInt
    let changeTag: String?
    let remoteDescription: String?
  }
  enum Choice { case device, cloud }

  private struct Checkpoint: Codable {
    let account: String
    let state: AppState
  }

  private static let accountKey = "Forma.CloudSync.account"
  private var account: String?
  private(set) var busy = false
  private(set) var message = ""
  private(set) var conflict: Conflict?
  @ObservationIgnored private var queued = false
  @ObservationIgnored private var retry: Task<Void, Never>?
  var enabled: Bool { account != nil }

  private var isUITesting: Bool {
    #if DEBUG
      return ProcessInfo.processInfo.arguments.contains("--uitesting")
    #else
      return false
    #endif
  }

  init() {
    if isUITesting { return }
    account = UserDefaults.standard.string(forKey: Self.accountKey)
  }

  func enable(_ store: Store) async {
    guard !busy, !enabled, !isUITesting else { return }
    busy = true
    do {
      let name = try await CKContainer.default().userRecordID().recordName
      guard !Task.isCancelled else { busy = false; return }
      account = name
      UserDefaults.standard.set(name, forKey: Self.accountKey)
      busy = false
      request(store)
    } catch {
      busy = false
      message = "Accesso a iCloud non riuscito. \(error.localizedDescription)"
    }
  }

  func disable() {
    guard !isUITesting else { return }
    account = nil
    UserDefaults.standard.removeObject(forKey: Self.accountKey)
    retry?.cancel()
    queued = false
    conflict = nil
    message = ""
    if FileManager.default.fileExists(atPath: Self.checkpointURL.path) {
      do { try FileManager.default.removeItem(at: Self.checkpointURL) }
      catch { message = "Impossibile rimuovere la copia di confronto locale. \(error.localizedDescription)" }
    }
  }

  func request(_ store: Store) {
    guard store.ready, enabled else { return }
    if busy { queued = true; return }
    run(store, choice: nil)
  }

  func resolve(_ choice: Choice, store: Store) {
    guard !busy, conflict != nil, enabled else { return }
    run(store, choice: choice)
  }

  private func run(_ store: Store, choice: Choice?) {
    guard let account else { return }
    busy = true
    retry?.cancel()
    let approved = conflict
    Task {
      do {
        try await exchange(store, account: account, choice: choice, approved: approved)
      } catch {
        if self.account == account {
          message = "Sincronizzazione in pausa. \(error.localizedDescription)"
          if let ck = error as? CKError {
            switch ck.code {
            case .networkFailure, .networkUnavailable, .serviceUnavailable, .requestRateLimited,
              .zoneBusy, .serverRecordChanged:
              let delay = max(3, ck.retryAfterSeconds ?? 60)
              retry = Task { [weak self, weak store] in
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled, let self, let store else { return }
                self.request(store)
              }
            default: break
            }
          }
        }
      }
      busy = false
      if queued {
        queued = false
        request(store)
      }
    }
  }

  private func verifyAccount(_ expected: String, container: CKContainer) async throws {
    let name = try await container.userRecordID().recordName
    guard account == expected else { throw CancellationError() }
    guard name == expected else {
      disable()
      message = "L’account iCloud è cambiato. Riattiva la sincronizzazione per usare questo account."
      throw CancellationError()
    }
  }

  private func exchange(_ store: Store, account: String, choice: Choice?, approved: Conflict?) async throws {
    let container = CKContainer.default()
    try await verifyAccount(account, container: container)
    let database = container.privateCloudDatabase
    let id = CKRecord.ID(recordName: "forma-archive-" + account)
    let record: CKRecord?
    do { record = try await database.record(for: id) }
    catch let error as CKError where error.code == .unknownItem { record = nil }

    let remote: AppState?
    if let record {
      guard (record["schema"] as? NSNumber)?.intValue == 1 else { throw FormaError.futureSchema }
      guard let url = (record["archive"] as? CKAsset)?.fileURL else {
        throw FormaError.unavailable("L’archivio iCloud è incompleto.")
      }
      remote = try await Self.readArchive(url)
    } else { remote = nil }
    let baseline = try await Self.readCheckpoint(account: account)
    let revision = store.revision
    let local = store.state
    var decision = await Self.compare(local: local, remote: remote, baseline: baseline)
    try await verifyAccount(account, container: container)
    guard store.revision == revision, !store.saving else {
      // The pending local save requests another pass; never apply an outdated choice.
      if !store.saving { queued = true }
      return
    }

    if let choice, let approved, approved.revision == revision,
      approved.changeTag == record?.recordChangeTag, decision == .conflict {
      switch choice {
      case .device: decision = .upload
      case .cloud where remote != nil: decision = .download
      case .cloud: break
      }
    }
    switch decision {
    case .conflict:
      conflict = Conflict(revision: revision, changeTag: record?.recordChangeTag,
                          remoteDescription: remote.map(Self.summary))
      message = remote == nil
        ? "La copia iCloud sincronizzata in precedenza è stata rimossa."
        : "Il dispositivo e iCloud contengono due versioni diverse."
      return
    case .upload:
      // Reusing the fetched record retains its change tag for the conditional save.
      let pending = record ?? CKRecord(recordType: "FormaSnapshot", recordID: id)
      let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? FileManager.default.removeItem(at: url) }
      try await Self.writeArchive(local, to: url)
      try await verifyAccount(account, container: container)
      pending["schema"] = NSNumber(value: 1)
      pending["archive"] = CKAsset(fileURL: url)
      let result = try await database.modifyRecords(
        saving: [pending], deleting: [], savePolicy: .ifServerRecordUnchanged, atomically: false)
      guard let saved = result.saveResults[id] else {
        throw FormaError.unavailable("iCloud non ha confermato il salvataggio.")
      }
      _ = try saved.get()
    case .download:
      guard let remote, await store.update({ $0 = remote }) else {
        throw FormaError.unavailable("La versione iCloud non è stata salvata sul dispositivo.")
      }
      store.deleted = []
    case .current:
      if remote == nil {
        conflict = nil
        message = "Nessun archivio su iCloud. Completa la configurazione per crearne uno."
        return
      }
    }

    guard self.account == account else { return }
    // Advance the baseline only after the receiving side has committed the snapshot.
    let common = decision == .download ? remote! : local
    try Self.saveCheckpoint(Checkpoint(account: account, state: common))
    conflict = nil
    message = "Sincronizzato alle \(Date.now.formatted(date: .omitted, time: .shortened))."
  }

  private static var checkpointURL: URL {
    URL.applicationSupportDirectory.appending(path: "Forma/CloudSync.checkpoint")
  }

  private nonisolated static func readArchive(_ url: URL) async throws -> AppState {
    let state = try JSONDecoder().decode(AppState.self, from: Data(contentsOf: url))
    try state.validate()
    return state
  }

  private nonisolated static func writeArchive(_ state: AppState, to url: URL) async throws {
    try JSONEncoder().encode(state).write(to: url, options: [.atomic, .completeFileProtection])
  }

  private static func readCheckpoint(account: String) async throws -> AppState? {
    guard FileManager.default.fileExists(atPath: checkpointURL.path) else { return nil }
    let checkpoint = try JSONDecoder().decode(Checkpoint.self, from: Data(contentsOf: checkpointURL))
    return checkpoint.account == account ? checkpoint.state : nil
  }

  private static func saveCheckpoint(_ checkpoint: Checkpoint) throws {
    var url = checkpointURL
    try JSONEncoder().encode(checkpoint).write(to: url, options: [.atomic, .completeFileProtection])
    var attributes = URLResourceValues()
    attributes.isExcludedFromBackup = true
    try url.setResourceValues(attributes)
  }

  private nonisolated static func compare(local: AppState, remote: AppState?, baseline: AppState?) async
    -> SnapshotDecision {
    SnapshotDecision.compare(local: local, remote: remote, baseline: baseline)
  }

  static func summary(_ state: AppState) -> String {
    "\(state.entries.count) voci nel diario · \(state.workouts.count) allenamenti · \(state.recipes.count) ricette"
  }
}

struct CloudSyncView: View {
  @Environment(Store.self) private var store
  @State private var choice: CloudSync.Choice?
  var body: some View {
    let sync = store.cloudSync
    Form {
      Section {
        Toggle("Sincronizza con iCloud", isOn: Binding(
          get: { sync.enabled },
          set: { enabled in
            if enabled { Task { await sync.enable(store) } } else { sync.disable() }
          }
        )).disabled(sync.busy)
      } footer: {
        Text("Forma salva il suo archivio nello spazio privato del tuo account iCloud e lo aggiorna quando apri l’app o salvi modifiche. I dati letti da Salute restano sul dispositivo. Disattivando la sincronizzazione conservi entrambe le copie.")
      }
      if sync.enabled || !sync.message.isEmpty || sync.busy {
        Section {
          if sync.busy { ProgressView("Sincronizzazione…") }
          if !sync.message.isEmpty { Text(sync.message) }
          if sync.enabled {
            Button("Sincronizza ora") { sync.request(store) }.disabled(sync.busy)
          }
        }
      }
      if let conflict = sync.conflict {
        Section("Scegli quale versione conservare") {
          LabeledContent("Dispositivo", value: CloudSync.summary(store.state))
          if let remote = conflict.remoteDescription { LabeledContent("iCloud", value: remote) }
          Button("Usa la versione del dispositivo") { choice = .device }
          if conflict.remoteDescription != nil {
            Button("Usa la versione iCloud") { choice = .cloud }
          }
        }.disabled(sync.busy)
      }
    }.navigationTitle("Sincronizzazione")
      .confirmationDialog("Sostituire l’archivio?", isPresented: Binding(
        get: { choice != nil }, set: { if !$0 { choice = nil } }
      ), titleVisibility: .visible, presenting: choice) { direction in
        Button("Conferma sostituzione", role: .destructive) {
          sync.resolve(direction, store: store)
        }
        Button("Annulla", role: .cancel) {}
      } message: { direction in
        Text(direction == .device
          ? "L’intero archivio di questo dispositivo sarà copiato in iCloud. Gli altri dispositivi potranno ricevere questa versione."
          : "L’intero archivio di questo dispositivo sarà sostituito dalla versione iCloud. Puoi prima esportare i dati locali dalle impostazioni.")
      }
  }
}
