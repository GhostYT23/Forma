import FormaCore
import SwiftUI

struct FoodSearchView: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  var mealID: UUID
  var date: Date
  var openScanner = false
  var onPick: ((Food, Double) -> Void)?
  @State private var query = ""
  @State private var filter = "Tutti"
  @State private var local: [Food] = []
  @State private var remote: [Food] = []
  @State private var loading = false
  @State private var message: String?
  @State private var missingCode: String?
  @State private var barcodeMessage: String?
  @State private var lookupActive = false
  @State private var localPending = true
  @State private var selected: Food?
  @State private var didOpenScanner = false
  @State private var scanner = false
  @State private var pendingCode: String?
  @State private var barcode = ""
  @State private var morePages = true
  @State private var page = 1
  @State private var lastQuery = ""
  @State private var remoteTask: Task<Void, Never>?
  var body: some View {
    List {
      Section {
        Picker("Mostra", selection: $filter) {
          ForEach(["Tutti", "Recenti", "Preferiti", "Ricette"], id: \.self) { Text($0) }
        }.pickerStyle(.segmented)
        Button {
          scanner = true
        } label: {
          Label("Scansiona un prodotto confezionato", systemImage: "barcode.viewfinder")
        }.disabled(lookupActive)
        HStack {
          TextField("Codice a barre", text: $barcode).keyboardType(.numberPad)
            .accessibilityIdentifier("barcode-input")
          Button("Cerca codice") { lookup(barcode) }.buttonStyle(.borderless).disabled(
            barcode.isEmpty || lookupActive)
        }
        if lookupActive { ProgressView("Ricerca del prodotto…") }
        if let barcodeMessage { Text(barcodeMessage).font(.footnote).foregroundStyle(.secondary) }
        if let missingCode, barcode == missingCode {
          NavigationLink {
            CustomFoodView(barcode: missingCode)
          } label: {
            Label("Crea questo prodotto", systemImage: "plus")
          }
        }
      }

      if filter == "Tutti", query.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 {
        Button {
          online(reset: true)
        } label: {
          Label("Cerca prodotti confezionati online", systemImage: "network")
        }.disabled(loading || lookupActive)
      }
      if filter == "Tutti" {
        if loading { ProgressView("Ricerca online…") }
        if let message { Text(message).font(.footnote).foregroundStyle(.secondary) }
      }
      if filter == "Tutti", !remote.isEmpty {
        Section("Prodotti italiani · Open Food Facts") {

          ForEach(remote) { food in foodRow(food) }
          if morePages {
            Button("Carica altri risultati") { online(reset: false) }.disabled(
              loading || lookupActive)
          }
          Text(
            "La ricerca online parte solo su richiesta. I prodotti aggiunti rimangono disponibili offline."
          ).font(.caption).foregroundStyle(.secondary)
        }
      }
      Section("Sul tuo iPhone · \(store.catalogCount) alimenti") {
        if localPending {
          ProgressView("Ricerca sul dispositivo…")
        } else if local.isEmpty {
          Text(
            query.isEmpty
              ? "Cerca un alimento o registra il primo preferito." : "Nessun risultato locale."
          ).foregroundStyle(.secondary)
        }
        ForEach(local) { food in foodRow(food) }
      }
      if barcode.isEmpty {
        NavigationLink {
          CustomFoodView()
        } label: {
          Label("Crea alimento personale", systemImage: "plus")
        }
      }
    }.navigationTitle(onPick == nil ? "Aggiungi alimento" : "Scegli ingrediente")
      .navigationBarTitleDisplayMode(.inline)
      .searchable(
        text: $query, placement: .navigationBarDrawer(displayMode: .always),
        prompt: "Cerca alimenti, es. pollo o riso"
      )
      .task(id: SearchKey(query: query, filter: filter, revision: store.revision)) {
        await refresh()
      }
      .onChange(of: query + "|" + filter) { _, _ in
        remoteTask?.cancel()
        remote = []
        morePages = true
        lookupActive = false
        barcodeMessage = nil
        loading = false
        message = nil
      }
      .onAppear {
        if openScanner && !didOpenScanner {
          didOpenScanner = true
          scanner = true
        }
      }
      .onDisappear {
        remoteTask?.cancel()
        lookupActive = false
        loading = false
      }
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { dismiss() } } }
      .sheet(item: $selected) { food in
        NavigationStack {
          FoodDetailView(
            food: food, mealID: mealID, date: date, onPick: onPick, onAdded: { dismiss() })
        }
      }
      .sheet(
        isPresented: $scanner,
        onDismiss: {
          if let code = pendingCode {
            pendingCode = nil
            barcode = code
            lookup(code)
          }
        }
      ) {
        ScannerView { code in
          pendingCode = code
          scanner = false
        }
      }
  }
  func foodRow(_ food: Food) -> some View {
    Button {
      selected = food
    } label: {
      VStack(alignment: .leading, spacing: 5) {
        HStack(alignment: .top) {
          Text(food.name).font(.subheadline.weight(.medium))
          Spacer()
          if store.state.favorites.contains(food.id) {
            Image(systemName: "star.fill").foregroundStyle(.orange)
          }
        }
        Text([food.brand, food.source].compactMap { $0 }.joined(separator: " · ")).font(.caption)
          .foregroundStyle(.secondary)
        Text(
          "\(number(food.nutrients[.energy],digits:0)) kcal / \(number(food.referenceAmount)) \(food.basis.label)"
        ).font(.caption).monospacedDigit().foregroundStyle(.secondary)
      }.foregroundStyle(.primary).padding(.vertical, 4)
    }
  }
  func refresh() async {
    do {
      localPending = true
      try Task.checkCancellation()
      let results = await store.localSearch(query, mode: filter)
      try Task.checkCancellation()
      local = results
      localPending = false
    } catch {}
  }
  func online(reset: Bool) {
    remoteTask?.cancel()
    let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard text.count >= 2 else { return }
    if reset || lastQuery != text {
      page = 1
      remote = []
      morePages = true
    }
    lastQuery = text
    lookupActive = false
    loading = true
    message = nil
    let requestedPage = page
    remoteTask = Task {
      do {
        let foods = try await store.provider.search(text, page: requestedPage)
        try Task.checkCancellation()
        guard text == query.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
        let existing = Set(remote.map(\.id))
        remote += foods.filter { !existing.contains($0.id) }
        page = requestedPage + 1
        morePages = !foods.isEmpty
        if !morePages {
          message = "Nessun altro prodotto trovato. Puoi creare un alimento personale."
        }
      } catch is CancellationError {} catch {
        if !Task.isCancelled { message = "Ricerca online: " + error.localizedDescription }
      }
      if !Task.isCancelled { loading = false }
    }
  }
  func lookup(_ code: String) {
    remoteTask?.cancel()
    missingCode = nil
    lookupActive = true
    loading = false
    barcodeMessage = nil
    remoteTask = Task {
      do {
        let food = try await store.lookup(code)
        try Task.checkCancellation()
        selected = food
      } catch FormaError.notFound {
        if !Task.isCancelled {
          missingCode = code
          barcodeMessage = "Codice assente dal catalogo italiano e da Open Food Facts."
        }
      } catch { if !Task.isCancelled { barcodeMessage = error.localizedDescription } }
      if !Task.isCancelled { lookupActive = false }
    }
  }
}
private struct SearchKey: Equatable {
  let query: String
  let filter: String
  let revision: UInt
}

struct FoodDetailView: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @State var food: Food
  @State var mealID: UUID
  var date: Date
  var onPick: ((Food, Double) -> Void)?
  var onAdded: () -> Void
  @State private var amount = "100"
  @State private var confirmed = false
  @State private var lastAmount: Double?
  var body: some View {
    Form {
      Section {
        Text(food.name).font(.title2.bold())
        if let brand = food.brand { Text(brand).foregroundStyle(.secondary) }
        if onPick == nil {
          LabeledContent("Giorno", value: date.formatted(date: .abbreviated, time: .omitted))
          Picker("Pasto", selection: $mealID) {
            ForEach(store.state.meals.filter { !$0.hidden }) { Text($0.name).tag($0.id) }
          }
        }
        HStack {
          TextField("Quantità", text: $amount).keyboardType(.decimalPad).accessibilityIdentifier(
            "food-amount")
          Text(food.basis.label).foregroundStyle(.secondary)
        }
        if let lastAmount {
          Button("Usa l’ultima quantità · \(number(lastAmount)) \(food.basis.label)") {
            amount = String(lastAmount)
          }
        }
        if !food.portions.isEmpty {
          Menu("Usa una porzione della fonte") {
            ForEach(food.portions) { portion in
              Button("\(portion.name) · \(number(portion.amount)) \(food.basis.label)") {
                amount = String(portion.amount)
              }
            }
          }
        }
      }
      if food.source == "Open Food Facts" {
        Section("Verifica etichetta") {
          Picker("Valori riferiti a", selection: $food.basis) {
            Text("100 g").tag(FoodBasis.g)
            Text("100 ml").tag(FoodBasis.ml)
          }
          Toggle("Confermo base e valori dell’etichetta", isOn: $confirmed)
          Text(
            "Cambiare base non converte grammi in millilitri: indica l’unità dichiarata sulla confezione."
          ).font(.caption).foregroundStyle(.secondary)
        }
      }
      Section {
        DisclosureGroup("Nutrienti nella quantità scelta") { NutrientRows(nutrients: preview) }
      }
      Section("Fonte e qualità") {
        Text(food.source)
        if !food.originalName.isEmpty { Text(food.originalName).font(.caption) }
        Text(food.license).font(.caption)
        if let url = URL(string: food.sourceURL), url.scheme == "https" {
          Link("Consulta la fonte", destination: url)
        }
        if let note = food.note { Text(note).font(.caption).foregroundStyle(.secondary) }
        Text("— indica un dato sconosciuto. * indica una somma parziale.").font(.caption)
          .foregroundStyle(.secondary)
      }
      if onPick == nil {
        Button(
          store.state.favorites.contains(food.id)
            ? "Rimuovi dai preferiti" : "Salva tra i preferiti"
        ) {
          Task {
            await store.update {
              if $0.favorites.contains(food.id) {
                $0.favorites.remove(food.id)
              } else {
                $0.favorites.insert(food.id)
                if food.source == "Open Food Facts" { $0.cache([food]) }
              }
            }
          }
        }
      }
    }.navigationTitle("Dettaglio alimento").navigationBarTitleDisplayMode(.inline)
      .safeAreaInset(edge: .bottom) {
        PrimaryButton(title: onPick == nil ? "Aggiungi al pasto" : "Aggiungi ingrediente") { add() }
          .disabled(!canAdd).padding().background(.regularMaterial)
      }
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { dismiss() } } }
      .onAppear { amount = food.basis == .portion ? "1" : "100" }
      .onChange(of: food.basis, initial: true) { _, basis in
        lastAmount =
          store.state.entries.last(where: {
            $0.food.id == food.id && $0.food.basis == basis
              && $0.food.referenceAmount == food.referenceAmount
          })?.amount
      }
  }
  var preview: Nutrients {
    (try? food.nutrition(for: NumericInput.parse(amount) ?? 0)) ?? Nutrients()
  }
  var canAdd: Bool {
    NumericInput.parse(amount).map { $0 > 0 } == true
      && (food.source != "Open Food Facts" || confirmed)
  }
  func add() {
    guard let quantity = NumericInput.parse(amount), canAdd else { return }
    if let onPick {
      onPick(food, quantity)
      onAdded()
    } else {
      Task {
        if await store.add(food, amount: quantity, meal: mealID, date: date) {
          UIImpactFeedbackGenerator(style: .light).impactOccurred()
          onAdded()
        }
      }
    }
  }
}
struct CustomFoodView: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  var existing: Food?
  @State var barcode = ""
  @State private var name = ""
  @State private var brand = ""
  @State private var basis: FoodBasis = .g
  @State private var values: [String: String] = [:]
  @State private var readingLabel = false
  @State private var loaded = false
  var body: some View {
    Form {
      Section {
        Button { readingLabel = true } label: {
          Label("Leggi etichetta nutrizionale", systemImage: "text.viewfinder")
        }
      }
      Section("Identità") {
        TextField("Nome alimento", text: $name)
        TextField("Marca (facoltativa)", text: $brand)
        TextField("Barcode (facoltativo)", text: $barcode).keyboardType(.numberPad)
        Picker("Valori per", selection: $basis) {
          Text("100 g").tag(FoodBasis.g)
          Text("100 ml").tag(FoodBasis.ml)
          Text("1 porzione").tag(FoodBasis.portion)
        }
      }
      Section {
        ForEach(Nutrient.allCases) { n in
          HStack {
            Text(n.title)
            Spacer()
            TextField(
              "Sconosciuto",
              text: Binding(get: { values[n.rawValue] ?? "" }, set: { values[n.rawValue] = $0 })
            ).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(minWidth: 80)
            Text(n.unit).foregroundStyle(.secondary)
          }
        }
      } header: {
        Text("Tabella nutrizionale")
      } footer: {
        Text(
          "Lascia vuoti i dati non disponibili. Per Quick Add puoi inserire solo calorie e macro. Zero significa che il nutriente è dichiarato assente."
        )
      }
    }.navigationTitle(existing == nil ? "Alimento personale" : "Modifica alimento").toolbar {
      ToolbarItem(placement: .confirmationAction) {
        Button("Salva") { save() }.disabled(
          name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }
    .sheet(isPresented: $readingLabel) {
      NutritionLabelScan { importedBasis, importedValues in
        basis = importedBasis
        values = importedValues
      }
    }
    .onAppear {
      guard !loaded else { return }
      loaded = true
      if let f = existing {
        name = f.name
        brand = f.brand ?? ""
        barcode = f.barcode ?? ""
        basis = f.basis
        values = f.nutrients.values.mapValues { String($0) }
      }
    }
  }
  func save() {
    do {
      var nutrients = Nutrients()
      for (key, text) in values where !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      {
        guard let v = NumericInput.parse(text), v >= 0 else {
          throw FormaError.invalid("Valore non valido per \(key).")
        }
        nutrients.values[key] = v
      }
      guard !nutrients.values.isEmpty else {
        throw FormaError.invalid("Inserisci almeno un valore nutrizionale.")
      }
      let code = barcode.isEmpty ? nil : try Barcode.canonical(barcode)
      let f = Food(
        id: existing?.id ?? UUID().uuidString,
        name: name.trimmingCharacters(in: .whitespacesAndNewlines),
        brand: brand.isEmpty ? nil : brand, barcode: code, basis: basis,
        referenceAmount: basis == .portion ? 1 : 100, nutrients: nutrients, updatedAt: Date())
      Task {
        if await store.update({ s in
          if let i = s.customFoods.firstIndex(where: { $0.id == f.id }) {
            s.customFoods[i] = f
          } else {
            s.customFoods.append(f)
          }
        }) {
          dismiss()
        }
      }
    } catch { store.error = error.localizedDescription }
  }
}
