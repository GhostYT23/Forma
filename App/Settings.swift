import FormaCore
import SwiftUI
import UniformTypeIdentifiers

struct GoalsView: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  var forDay: LocalDay?
  var draft: PlanDraft?
  var onConfirm: (() -> Void)?
  @State private var name = ""
  @State private var energy = ""
  @State private var protein = ""
  @State private var carbs = ""
  @State private var fat = ""
  @State private var fiber = ""
  @State private var water = ""
  @State private var split: MacroSplit = .balanced
  @State private var loaded = false

  var body: some View {
    Form {
      if let estimate = draft?.estimate, let intent = draft?.intent {
        Section {
          ProgressView(value: 3, total: 3).accessibilityLabel("Passaggio 3 di 3")
          Text(intent.title).font(.headline)
          Text("\(number(estimate.targets.energy, digits: 0)) kcal")
            .font(.system(.largeTitle, design: .rounded, weight: .bold))
            .accessibilityIdentifier("plan-estimate")
          Text("Mantenimento stimato di \(number(estimate.maintenance, digits: 0)) kcal al giorno. \(adjustment(intent))")
            .font(.subheadline)
        } footer: {
          Text("È una stima orientativa. Controlla i valori prima di confermare. Fibre e acqua restano modificabili separatamente.")
        }
      }
      if forDay == nil {
        Section("Profilo") {
          TextField("Nome (facoltativo)", text: $name)
          if draft == nil, let intent = store.state.intent {
            LabeledContent("Obiettivo", value: intent.title)
          }
        }
      }
      Section {
        field("Calorie", "kcal", $energy)
        Picker("Ripartizione", selection: $split) {
          Text("Bilanciata").tag(MacroSplit.balanced)
          Text("Più proteine").tag(MacroSplit.protein)
          Text("Più carboidrati").tag(MacroSplit.carbs)
        }
        let p = split.percentages
        Text("\(p.protein)% proteine · \(p.carbs)% carboidrati · \(p.fat)% grassi")
          .font(.subheadline).foregroundStyle(.secondary)
        Button("Calcola i macro dalle calorie") { distribute() }
          .accessibilityIdentifier("distribute")
      } header: {
        Text(forDay.map { "Obiettivi del \($0.rawValue)" } ?? "Energia giornaliera")
      } footer: {
        Text("Premi Calcola per sostituire i grammi qui sotto con la ripartizione scelta. Puoi anche inserire i tuoi valori direttamente.")
      }
      Section {
        field("Proteine", "g", $protein)
        field("Carboidrati", "g", $carbs)
        field("Grassi", "g", $fat)
        if let macroEnergy {
          Text("I macro inseriti corrispondono a circa \(number(macroEnergy, digits: 0)) kcal con il calcolo 4/4/9. Controlla la differenza con le calorie scelte.")
            .font(.footnote).foregroundStyle(.secondary)
        }
      } header: { Text("Macronutrienti") }
      Section {
        field("Fibre", "g", $fiber)
        field("Acqua", "ml", $water)
      } footer: {
        Text("Fibre e acqua sono riferimenti modificabili. Le esigenze individuali possono variare.")
      }
      Section {
        PrimaryButton(title: store.state.onboarded ? "Salva obiettivi" : "Inizia con Forma",
                      icon: "checkmark") { save() }.listRowBackground(Color.clear)
      }
    }.navigationTitle(draft == nil ? "Obiettivi" : "Il tuo piano")
      .scrollDismissesKeyboard(.immediately)
      .onAppear {
        guard !loaded else { return }
        loaded = true
        let g = draft?.estimate?.targets ?? forDay.map { store.state.goals(on: $0) } ?? store.state.goals
        name = draft?.name ?? store.state.name
        split = (draft == nil ? store.state.intent : draft?.intent)?.distribution ?? .balanced
        if store.state.onboarded || draft?.estimate != nil {
          energy = String(g.energy)
          setMacros(g)
        }
        fiber = String(g.fiber)
        water = String(g.water)
      }
  }

  private func adjustment(_ intent: NutritionIntent) -> String {
    switch intent {
    case .maintain: "Il piano parte da questa stima."
    case .lose: "La proposta riduce la stima del 10%."
    case .gain: "La proposta aumenta la stima del 5%."
    }
  }

  private func setMacros(_ goals: Goals) {
    protein = String(goals.protein)
    carbs = String(goals.carbs)
    fat = String(goals.fat)
  }

  private func distribute() {
    guard let value = NumericInput.parse(energy), value > 0 else {
      store.error = "Inserisci le calorie giornaliere prima di calcolare i macro."
      return
    }
    do {
      var g = Goals()
      g.energy = value
      setMacros(try split.applying(to: g))
    } catch { store.error = error.localizedDescription }
  }

  private var macroEnergy: Double? {
    guard let protein = NumericInput.parse(protein), let carbs = NumericInput.parse(carbs),
      let fat = NumericInput.parse(fat), let goal = NumericInput.parse(energy)
    else { return nil }
    let estimate = 4 * protein + 4 * carbs + 9 * fat
    return abs(estimate - goal) > 20 ? estimate : nil
  }

  private func field(_ title: String, _ unit: String, _ value: Binding<String>) -> some View {
    HStack {
      Text(title)
      TextField(title, text: value).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
        .accessibilityIdentifier("goal-\(title)")
      Text(unit).font(.caption).foregroundStyle(.secondary)
    }
  }

  private func save() {
    guard let e = NumericInput.parse(energy), let p = NumericInput.parse(protein),
      let c = NumericInput.parse(carbs), let f = NumericInput.parse(fat),
      let fi = NumericInput.parse(fiber), let w = NumericInput.parse(water)
    else {
      store.error = "Inserisci calorie, macro, fibre e acqua. Puoi calcolare i macro partendo dalle calorie."
      return
    }
    var g = forDay.map { store.state.goals(on: $0) } ?? store.state.goals
    g.energy = e
    g.protein = p
    g.carbs = c
    g.fat = f
    g.fiber = fi
    g.water = w
    let saved = g
    let wasOnboarded = store.state.onboarded
    Task {
      if await store.update({ s in
        if let forDay {
          s.dayGoals[forDay.rawValue] = saved
        } else {
          try s.confirmPlan(name: name, intent: draft == nil ? s.intent : draft?.intent, targets: saved)
        }
      }), wasOnboarded {
        if let onConfirm { onConfirm() } else { dismiss() }
      }
    }
  }
}
struct SettingsView: View {
  @Environment(Store.self) private var store
  @State private var export = false
  @State private var document = JSONDocument(data: Data())
  @State private var reset = false
  @State private var deleteText = ""
  var body: some View {
    Form {
      Section("Personalizza") {
        NavigationLink("Profilo e obiettivi") { GoalsView() }
        Button { store.presentingPlan = true } label: { Label("Ricalcola obiettivi", systemImage: "slider.horizontal.3") }
        NavigationLink("Obiettivi di oggi") { GoalsView(forDay: LocalDay(Date())) }
        NavigationLink("Vitamine e minerali: riferimenti") { NutrientGoalsView() }
        NavigationLink("Gestisci pasti") { MealsView() }
        Picker(
          "Aspetto",
          selection: Binding(
            get: { store.state.theme }, set: { v in Task { await store.update { $0.theme = v } } })
        ) {
          Text("Sistema").tag("system")
          Text("Chiaro").tag("light")
          Text("Scuro").tag("dark")
        }
      }
#if !FORMA_PERSONALE
      Section("Integrazioni") {
        NavigationLink {
          HealthView()
        } label: {
          Label("Salute", systemImage: "heart")
        }
        NavigationLink {
          CloudSyncView()
        } label: {
          Label("Sincronizzazione iCloud", systemImage: "icloud")
        }
      }
#endif
      Section("Il tuo catalogo") {
        NavigationLink("Alimenti personali (\(store.state.customFoods.count))") {
          PersonalFoodsView()
        }
        NavigationLink("Ricette") { RecipesView() }
        LabeledContent("Catalogo offline", value: "\(store.catalogCount) alimenti")
      }
      Section("Dati") {
        Button("Esporta tutti i dati in JSON") {
          do {
            let e = JSONEncoder()
            e.outputFormatting = [.prettyPrinted, .sortedKeys]
            document = JSONDocument(data: try e.encode(store.state))
            export = true
          } catch { store.error = error.localizedDescription }
        }
        Button("Cancella i dati su questo dispositivo", role: .destructive) {
          deleteText = ""
          reset = true
        }
        Text(
          "Forma salva il diario sul dispositivo. Per le ricerche online invia a Open Food Facts il testo o il codice a barre."
        ).font(.caption).foregroundStyle(.secondary)
      }
      Section("Forma") {
        LabeledContent("Versione", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—")
        Link("Licenza di Forma · MIT-NC", destination: URL(string: "https://github.com/GhostYT23/Forma/blob/main/LICENSE")!)
        Link("Guida e metodo di calcolo", destination: URL(string: "https://github.com/GhostYT23/Forma/blob/main/Docs/GUIDA.md")!)
        Link("Privacy", destination: URL(string: "https://github.com/GhostYT23/Forma/blob/main/Docs/PRIVACY.md")!)
        Link("Segnala un problema o proponi un’idea", destination: URL(string: "https://github.com/GhostYT23/Forma/issues/new/choose")!)
        Text("Le segnalazioni sono pubbliche. Evita dati sanitari, immagini del diario e backup personali.").font(.caption).foregroundStyle(.secondary)
      }
      Section("Fonti") {
        Link(
          "USDA FoodData Central · CC0",
          destination: URL(string: "https://fdc.nal.usda.gov/api-guide/")!)
        Link(
          "Open Food Facts · ODbL / DbCL",
          destination: URL(string: "https://world.openfoodfacts.org/terms-of-use")!)
        Text(
          "USDA SR Legacy 2018. Molti nomi restano in inglese, con sinonimi italiani. I carboidrati USDA includono le fibre; quelli sulle etichette UE generalmente no. Le calorie dichiarate vengono conservate."
        ).font(.caption).foregroundStyle(.secondary)
      }
    }.navigationTitle("Impostazioni")
      .sheet(isPresented: Binding(get: { store.presentingPlan }, set: { store.presentingPlan = $0 })) {
        PlanSetup()
          .disabled(store.saving)
          .interactiveDismissDisabled(store.saving)
          .alert("Controlla il piano", isPresented: Binding(
            get: { store.error != nil }, set: { if !$0 { store.error = nil } })
          ) { Button("OK") { store.error = nil } } message: { Text(store.error ?? "") }
      }
      .fileExporter(
        isPresented: $export, document: document, contentType: .json,
        defaultFilename: "Forma-backup"
      ) { result in if case .failure(let e) = result { store.error = e.localizedDescription } }
      .alert("Cancella i dati su questo dispositivo", isPresented: $reset) {
        TextField("Scrivi ELIMINA", text: $deleteText)
        Button("Annulla", role: .cancel) {}
        Button("Cancella", role: .destructive) {
          if deleteText == "ELIMINA" {
#if !FORMA_PERSONALE
            store.cloudSync.disable()
#endif
            Task { if await store.update({ $0 = AppState() }) { store.deleted = [] } }
          }
        }
      } message: {
#if FORMA_PERSONALE
        Text("Diario, ricette, peso e allenamenti saranno rimossi da questo dispositivo.")
#else
        Text(
          "Diario, ricette, peso e allenamenti saranno rimossi da questo dispositivo. La sincronizzazione verrà disattivata su questo dispositivo. La copia eventualmente presente su iCloud sarà conservata."
        )
#endif
      }
  }
}
struct PersonalFoodsView: View {
  @Environment(Store.self) private var store
  var body: some View {
    List {
      ForEach(store.state.customFoods) { food in
        NavigationLink(food.name) { CustomFoodView(existing: food) }.swipeActions {
          Button("Elimina", role: .destructive) {
            Task {
              await store.update {
                $0.customFoods.removeAll { $0.id == food.id }
                $0.favorites.remove(food.id)
              }
            }
          }
        }
      }
    }.navigationTitle("Alimenti personali").toolbar {
      NavigationLink {
        CustomFoodView()
      } label: {
        Image(systemName: "plus")
      }
    }
  }
}
struct JSONDocument: FileDocument {
  static var readableContentTypes: [UTType] { [.json] }
  var data: Data
  init(data: Data) { self.data = data }
  init(configuration: ReadConfiguration) throws {
    data = configuration.file.regularFileContents ?? Data()
  }
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: data)
  }
}
