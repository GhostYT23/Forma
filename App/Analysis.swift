import Charts
import FormaCore
import SwiftUI

struct AnalysisView: View {
  @Environment(Store.self) private var store
  @State private var days = 7
  @State private var selected: Date?
  var body: some View {
    let points = Statistics.dailyEnergy(state: store.state, end: store.date, days: days)
    List {
      Section {
        Picker("Periodo", selection: $days) {
          Text("7 giorni").tag(7)
          Text("30 giorni").tag(30)
          Text("90 giorni").tag(90)
        }.pickerStyle(.segmented)
        DayPicker()
      }
      Section("Calorie registrate") {
        if points.isEmpty {
          EmptyHint(
            title: "I tuoi dati, nel tempo", detail: "Registra un pasto per iniziare.",
            icon: "chart.bar")
        } else {
          Chart(points) { p in
            BarMark(x: .value("Giorno", p.date, unit: .day), y: .value("kcal", p.value))
              .foregroundStyle(.green.gradient)
          }.chartXSelection(value: $selected).frame(height: 220)
          if let selected,
            let p = points.first(where: { Calendar.current.isDate($0.date, inSameDayAs: selected) })
          {
            Text(
              "\(p.date.formatted(date:.abbreviated,time:.omitted)): \(number(p.value,digits:0)) kcal"
            )
          }
          Text(
            "Media sui \(points.count) giorni registrati: \(number(points.map(\.value).reduce(0,+)/Double(points.count),digits:0)) kcal"
          ).font(.subheadline)
          Text(
            "I giorni senza registrazioni sono esclusi. Le somme possono essere parziali: consulta la copertura dei nutrienti."
          ).font(.caption).foregroundStyle(.secondary)
        }
      }
      Section("Esplora") {
        NavigationLink {
          NutrientsView()
        } label: {
          Label("Vitamine, minerali e copertura", systemImage: "leaf")
        }
        NavigationLink {
          BodyView()
        } label: {
          Label("Peso e andamento", systemImage: "scalemass")
        }
        NavigationLink {
          ExerciseHistoryList()
        } label: {
          Label("Progressi in palestra", systemImage: "dumbbell")
        }
        NavigationLink {
          WaterView()
        } label: {
          Label("Idratazione", systemImage: "drop")
        }
      }
    }.navigationTitle("Analisi")
  }
}
struct NutrientsView: View {
  @Environment(Store.self) private var store
  @State private var days = 7
  @State private var expanded: NutrientGroup?
  var endDate: Date? = nil

  var body: some View {
    let end = endDate ?? store.date
    let dates = (0..<days).compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: end) }
    let period = DiaryPeriod(state: store.state, days: dates.map { LocalDay($0) })
    let loggedDays = Set(period.entries.map(\.day)).count
    let goals = store.state.goals(on: LocalDay(end))

    List {
      Section {
        VStack(alignment: .leading, spacing: 14) {
          Picker("Periodo", selection: $days) {
            ForEach([1, 7, 14, 30], id: \.self) { count in
              Text(count == 1 ? "1 giorno" : "\(count) gg").tag(count)
            }
          }.pickerStyle(.segmented)
          Text(days == 1 ? end.formatted(date: .long, time: .omitted)
               : "\((dates.last ?? end).formatted(date: .abbreviated, time: .omitted)) – \(end.formatted(date: .abbreviated, time: .omitted))")
            .font(.headline)
          VStack(alignment: .leading, spacing: 6) {
            ProgressView(value: Double(loggedDays), total: Double(days)).tint(.teal)
              .accessibilityHidden(true)
            Text("Giorni con registrazioni: \(loggedDays) su \(days)")
              .font(.subheadline).foregroundStyle(.secondary)
          }
        }.padding(.vertical, 6)
      }
      Section("Categorie") {
        ForEach(NutrientGroup.allCases, id: \.self) { group in
          DisclosureGroup(isExpanded: Binding(
            get: { expanded == group },
            set: { isOpen in expanded = isOpen ? group : nil }
          )) {
            ForEach(Nutrient.allCases.filter { NutrientGroup.group(for: $0) == group }) { nutrient in
              let coverage = NutrientCoverage(period.entries, nutrient: nutrient)
              NavigationLink {
                NutrientDetail(
                  nutrient: nutrient, period: period, coverage: coverage,
                  reference: goals.target(nutrient))
              } label: {
                LabeledContent(nutrient.title) {
                  VStack(alignment: .trailing, spacing: 2) {
                    Text(coverage.total.map { "\(number($0)) \(nutrient.unit)" } ?? "—")
                      .monospacedDigit()
                    if coverage.total != nil && coverage.knownEntries < coverage.entries {
                      Text("Parziale").font(.caption2)
                    }
                  }
                }
              }.accessibilityIdentifier("nutrient-\(nutrient.rawValue)")
            }
          } label: {
            Label {
              Text(group.rawValue).font(.headline).foregroundStyle(.primary)
            } icon: {
              Image(systemName: group.symbol).foregroundStyle(group.color)
                .frame(width: 34, height: 34)
                .background(group.color.opacity(0.13), in: RoundedRectangle(cornerRadius: 10))
            }.padding(.vertical, 4)
          }
        }
      }
      Section {
        NavigationLink {
          NutrientGoalsView()
        } label: {
          Label("Riferimenti personali", systemImage: "slider.horizontal.3")
        }
      }
    }.navigationTitle("Nutrienti")
  }
}

private enum NutrientGroup: String, CaseIterable {
  case energy = "Energia e macronutrienti"
  case fats = "Grassi e colesterolo"
  case vitamins = "Vitamine"
  case minerals = "Minerali e sale"

  static func group(for nutrient: Nutrient) -> Self {
    switch nutrient {
    case .energy, .protein, .carbs, .fat, .sugar, .fiber: .energy
    case .saturated, .monoFat, .polyFat, .cholesterol: .fats
    case .vitaminA, .b1, .b2, .b3, .b5, .b6, .biotin, .folate, .b12, .vitaminC, .vitaminD,
      .vitaminE, .vitaminK: .vitamins
    case .salt, .sodium, .calcium, .iron, .magnesium, .phosphorus, .potassium, .zinc, .copper,
      .manganese, .selenium, .iodine: .minerals
    }
  }

  var symbol: String {
    switch self {
    case .energy: "flame.fill"
    case .fats: "drop.fill"
    case .vitamins: "leaf.fill"
    case .minerals: "diamond.fill"
    }
  }
  var color: Color {
    switch self {
    case .energy: .orange
    case .fats: .indigo
    case .vitamins: .green
    case .minerals: .teal
    }
  }
}

private struct NutrientDetail: View {
  let nutrient: Nutrient
  let period: DiaryPeriod
  let coverage: NutrientCoverage
  let reference: Double?

  var body: some View {
    let assessment = period.assessment(coverage: coverage, reference: reference)
    let sources = period.topSources(for: nutrient)
    List {
      Section {
        VStack(alignment: .leading, spacing: 6) {
          Text("Totale noto nel periodo").font(.subheadline).foregroundStyle(.secondary)
          Text(coverage.total.map { "\(number($0)) \(nutrient.unit)" } ?? "Nessun dato")
            .font(.title.bold()).monospacedDigit()
        }.padding(.vertical, 4)
        if coverage.entries > 0 {
          ProgressView(value: coverage.ratio) {
            Text("Copertura dei dati")
          } currentValueLabel: {
            Text(coverage.ratio, format: .percent.precision(.fractionLength(0)))
          }.tint(coverage.knownEntries == coverage.entries ? .green : .orange)
          Text("Voci con valore completo: \(coverage.knownEntries) su \(coverage.entries).")
            .font(.footnote).foregroundStyle(.secondary)
        }
      }
      Section {
        if let reference {
          LabeledContent("Riferimento al giorno", value: "\(number(reference)) \(nutrient.unit)")
        }
        Text(assessment.status.rawValue).font(.headline)
      } header: {
        Text("Confronto")
      } footer: {
        Text("Il confronto richiede almeno 7 giorni. Ogni giorno del periodo deve contenere registrazioni ed essere segnato come completo, con un valore noto per ogni voce. I dati descrivono il diario e non consentono di diagnosticare carenze.")
      }
      if !sources.isEmpty {
        Section("Principali voci registrate") {
          ForEach(sources) { entry in
            LabeledContent(entry.food.name) {
              VStack(alignment: .trailing, spacing: 2) {
                Text("\(number(entry.total[nutrient])) \(nutrient.unit)").monospacedDigit()
                if entry.total.partial.contains(nutrient.rawValue) { Text("Parziale").font(.caption2) }
              }
            }
          }
        }
      }
    }.navigationTitle(nutrient.title).navigationBarTitleDisplayMode(.inline)
  }
}

struct NutrientGoalsView: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @State private var values: [String: String] = [:]
  var body: some View {
    Form {
      Section {
        Text(
          "Inserisci riferimenti adatti al tuo caso, per esempio concordati con un professionista. Un campo vuoto disattiva il confronto."
        )
      }
      ForEach(
        Nutrient.allCases.filter {
          ![Nutrient.energy, .protein, .carbs, .fat, .fiber].contains($0)
        }
      ) { n in
        HStack {
          Text(n.title)
          TextField(
            "Non configurato",
            text: Binding(get: { values[n.rawValue] ?? "" }, set: { values[n.rawValue] = $0 })
          ).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
          Text(n.unit).foregroundStyle(.secondary)
        }
      }
    }.navigationTitle("Riferimenti personali")
      .onAppear { values = store.state.goals.customNutrients.mapValues { String($0) } }
      .toolbar { Button("Salva") { save() } }
  }
  func save() {
    var result: [String: Double] = [:]
    for (k, v) in values where !v.isEmpty {
      guard let n = NumericInput.parse(v), n > 0 else {
        store.error = "Inserisci riferimenti positivi o lascia il campo vuoto."
        return
      }
      result[k] = n
    }
    let saved = result
    Task { if await store.update({ $0.goals.customNutrients = saved }) { dismiss() } }
  }
}
struct BodyView: View {
  @Environment(Store.self) private var store
  @State private var kg = ""
  @State private var date = Date()
  var body: some View {
    let measurements = store.state.body.sorted { $0.date < $1.date }
    let daily = Statistics.dailyWeight(measurements)
    let trend = Statistics.rollingWeight(daily: daily)
    List {
      Section("Registra peso") {
        TextField("Peso in kg", text: $kg).keyboardType(.decimalPad)
        DatePicker("Misurato", selection: $date, in: ...Date())
        Button("Salva misurazione") {
          guard let value = NumericInput.parse(kg), value > 0 else { return }
          Task {
            if await store.update({ $0.body.append(BodyEntry(date: date, kg: value)) }) { kg = "" }
          }
        }.disabled(NumericInput.parse(kg).map { $0 > 0 } != true)
      }
      if !measurements.isEmpty {
        Section("Andamento") {
          Chart {
            ForEach(daily) { p in
              PointMark(x: .value("Data", p.date), y: .value("kg", p.value)).foregroundStyle(
                .secondary)
            }
            ForEach(trend) { p in
              LineMark(x: .value("Data", p.date), y: .value("kg", p.value)).foregroundStyle(.green)
            }
          }.chartYScale(domain: .automatic(includesZero: false)).frame(height: 220)
          Text(
            "Punti: media dello stesso giorno. Linea: media dei giorni misurati negli ultimi 7 giorni, senza riempire i giorni assenti."
          ).font(.caption).foregroundStyle(.secondary)
          if let last = measurements.last {
            LabeledContent("Ultimo peso", value: "\(number(last.kg)) kg")
          }
        }
      }
      Section("Misurazioni") {
        ForEach(measurements.reversed()) { b in
          LabeledContent(
            b.date.formatted(date: .abbreviated, time: .shortened), value: "\(number(b.kg)) kg"
          ).swipeActions {
            Button("Elimina", role: .destructive) {
              Task { await store.update { $0.body.removeAll { $0.id == b.id } } }
            }
          }
        }
      }
      Section {
        Text(
          "Le oscillazioni di peso non corrispondono automaticamente a variazioni di grasso corporeo."
        ).font(.caption).foregroundStyle(.secondary)
      }
    }.navigationTitle("Peso corporeo")
  }
}
struct WaterView: View {
  @Environment(Store.self) private var store
  @State private var ml = "250"
  var body: some View {
    List {
      Section {
        DayPicker()
        TextField("Quantità in ml", text: $ml).keyboardType(.decimalPad)
        Button("Aggiungi acqua") {
          guard let v = NumericInput.parse(ml), v > 0 else { return }
          Task { await store.update { $0.water.append(WaterEntry(day: store.day, ml: v)) } }
        }.disabled(NumericInput.parse(ml).map { $0 > 0 } != true)
      }
      Section("Registrazioni") {
        ForEach(store.state.water.filter { $0.day == store.day }) { w in
          Text("\(number(w.ml,digits:0)) ml").swipeActions {
            Button("Elimina", role: .destructive) {
              Task { await store.update { $0.water.removeAll { $0.id == w.id } } }
            }
          }
        }
      }
    }.navigationTitle("Idratazione")
  }
}
