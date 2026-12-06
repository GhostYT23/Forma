import FormaCore
import SwiftUI
import UniformTypeIdentifiers

struct GoalsView: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  var onboarding = false
  var forDay: LocalDay?
  @State private var name = ""
  @State private var energy = ""
  @State private var protein = ""
  @State private var carbs = ""
  @State private var fat = ""
  @State private var fiber = ""
  @State private var water = ""
  var body: some View {
    Form {
      if onboarding {
        Section {
          Image(systemName: "leaf.fill").font(.system(size: 44)).foregroundStyle(.green)
          Text("Trova il tuo ritmo.").font(.largeTitle.bold())
          Text("Alimentazione, allenamenti e progressi. Sul tuo iPhone, senza account.")
            .foregroundStyle(.secondary)
        }
      }
#if !FORMA_PERSONALE
      if onboarding {
        Section {
          NavigationLink("Recupera Forma da iCloud") { CloudSyncView() }
        }
      }
#endif
      if forDay == nil { Section("Profilo") { TextField("Nome (facoltativo)", text: $name) } }
      Section {
        field("Calorie", "kcal", $energy)
        field("Proteine", "g", $protein)
        field("Carboidrati", "g", $carbs)
        field("Grassi", "g", $fat)
        field("Fibre", "g", $fiber)
        field("Acqua", "ml", $water)
      } header: {
        Text(forDay.map { "Obiettivi del \($0.rawValue)" } ?? "Obiettivi giornalieri")
      } footer: {
        Text(
          "I valori iniziali sono esempi modificabili, non una prescrizione personalizzata. Puoi configurarli ora o confermarli per iniziare."
        )
      }
      if let macroEnergy {
        Section {
          Text(
            "Questi macro corrispondono a circa \(number(macroEnergy, digits: 0)) kcal con il calcolo 4/4/9. L’obiettivo calorico resta quello che scegli. Fibre e convenzioni delle fonti possono creare differenze."
          ).font(.caption).foregroundStyle(.secondary)
        }
      }
      Section {
        PrimaryButton(title: onboarding ? "Inizia con Forma" : "Salva obiettivi", icon: "checkmark")
        { save() }.listRowBackground(Color.clear)
      }
    }.navigationTitle(onboarding ? "Benvenuto" : "Obiettivi").onAppear {
      let g = forDay.map { store.state.goals(on: $0) } ?? store.state.goals
      name = store.state.name
      energy = String(g.energy)
      protein = String(g.protein)
      carbs = String(g.carbs)
      fat = String(g.fat)
      fiber = String(g.fiber)
      water = String(g.water)
    }
  }
  private var macroEnergy: Double? {
    guard let protein = NumericInput.parse(protein), let carbs = NumericInput.parse(carbs),
      let fat = NumericInput.parse(fat), let goal = NumericInput.parse(energy)
    else { return nil }
    let estimate = 4 * protein + 4 * carbs + 9 * fat
    return abs(estimate - goal) > 20 ? estimate : nil
  }

  func field(_ title: String, _ unit: String, _ value: Binding<String>) -> some View {
    HStack {
      Text(title)
      TextField(title, text: value).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
        .accessibilityIdentifier("goal-\(title)")
      Text(unit).font(.caption).foregroundStyle(.secondary)
    }
  }
  func save() {
    guard let e = NumericInput.parse(energy), let p = NumericInput.parse(protein),
      let c = NumericInput.parse(carbs), let f = NumericInput.parse(fat),
      let fi = NumericInput.parse(fiber), let w = NumericInput.parse(water)
    else {
      store.error = "Controlla i valori inseriti."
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
    Task {
      if await store.update({ s in
        if let forDay {
          s.dayGoals[forDay.rawValue] = saved
        } else {
          s.goals = saved
          s.name = name
        }
        s.onboarded = true
      }) {
        dismiss()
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
