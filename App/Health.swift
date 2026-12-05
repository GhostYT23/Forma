import HealthKit
import SwiftUI

struct HealthView: View {
  @Environment(\.scenePhase) private var scenePhase
  @State private var request: UUID?
  @State private var loading = false
  @State private var message: String?
  @State private var report: HealthDay?

  var body: some View {
    List {
      if HKHealthStore.isHealthDataAvailable() {
        Section {
          if let report {
            LabeledContent("Passi", value: report.steps.display(unit: "", digits: 0))
            LabeledContent("Energia attiva", value: report.energy.display(unit: "kcal", digits: 0))
            LabeledContent("Ultimo peso", value: report.weight.display(unit: "kg", digits: 1))
          }
          if loading {
            ProgressView("Lettura da Salute…")
          } else {
            Button(report == nil ? "Leggi da Salute" : "Aggiorna") {
              request = UUID()
            }
          }
        } header: {
          if let report {
            Text(report.date, format: .dateTime.weekday(.wide).day().month(.wide))
          } else {
            Text("Oggi")
          }
        } footer: {
          if let report, report.hasUnavailableValues {
            Text("Un valore può mancare se oggi non ci sono misurazioni o se l’accesso è limitato. Puoi controllare i permessi nell’app Salute.")
          }
        }
        if let message {
          Section { Text(message).foregroundStyle(.secondary) }
        }
        Section("Accesso ai dati") {
          Text("Scegli in Salute quali dati condividere con Forma. Forma usa passi, energia attiva e peso solo per mostrarli in questa schermata.")
        }
      } else {
        ContentUnavailableView("Salute non disponibile", systemImage: "heart.slash",
                               description: Text("Questo dispositivo non supporta l’accesso ai dati di Salute."))
      }
    }
    .navigationTitle("Salute")
    .task(id: request) {
      guard request != nil else { return }
      await load()
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active, report != nil, !loading { request = UUID() }
    }
    .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
      if report != nil, !loading { request = UUID() }
    }
  }

  @MainActor private func load() async {
    loading = true
    message = nil
    defer { if !Task.isCancelled { loading = false } }
    let store = HKHealthStore()
    let steps = HKQuantityType(.stepCount)
    let energy = HKQuantityType(.activeEnergyBurned)
    let weight = HKQuantityType(.bodyMass)
    do {
      try await store.requestAuthorization(toShare: [], read: [steps, energy, weight])
      try Task.checkCancellation()
      let now = Date()
      let predicate = HKQuery.predicateForSamples(
        withStart: Calendar.current.startOfDay(for: now), end: now, options: .strictStartDate)
      let stepCount = await total(type: steps, unit: .count(), predicate: predicate, store: store)
      let calories = await total(type: energy, unit: .kilocalorie(), predicate: predicate, store: store)
      let lastWeight = await HealthValue.read {
        let query = HKSampleQueryDescriptor(
          predicates: [.quantitySample(type: weight, predicate: predicate)],
          sortDescriptors: [SortDescriptor(\HKQuantitySample.endDate, order: .reverse)], limit: 1)
        return try await query.result(for: store).first?.quantity.doubleValue(for: .gramUnit(with: .kilo))
      }
      try Task.checkCancellation()
      report = HealthDay(date: now, steps: stepCount, energy: calories, weight: lastWeight)
    } catch {
      guard !Task.isCancelled else { return }
      report = nil
      message = "Accesso a Salute non disponibile. Controlla i permessi nell’app Salute e riprova."
    }
  }

  private func total(type: HKQuantityType, unit: HKUnit, predicate: NSPredicate, store: HKHealthStore) async -> HealthValue {
    await HealthValue.read {
      let query = HKStatisticsQueryDescriptor(
        predicate: .quantitySample(type: type, predicate: predicate), options: .cumulativeSum)
      return try await query.result(for: store)?.sumQuantity()?.doubleValue(for: unit)
    }
  }
}

private struct HealthDay {
  let date: Date
  let steps: HealthValue
  let energy: HealthValue
  let weight: HealthValue

  var hasUnavailableValues: Bool {
    [steps, energy, weight].contains { value in
      if case .known = value { return false }
      return true
    }
  }
}

private enum HealthValue {
  case known(Double), missing, failed

  static func read(_ operation: () async throws -> Double?) async -> Self {
    do {
      if let value = try await operation() { return .known(value) }
      return .missing
    } catch let error as HKError where error.code == .errorNoData {
      return .missing
    } catch {
      return .failed
    }
  }

  func display(unit: String, digits: Int) -> String {
    switch self {
    case let .known(value):
      return unit.isEmpty ? number(value, digits: digits) : "\(number(value, digits: digits)) \(unit)"
    case .missing: return "Nessun dato"
    case .failed: return "Non disponibile"
    }
  }
}
