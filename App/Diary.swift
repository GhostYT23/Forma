import FormaCore
import SwiftUI

struct DiaryView: View {
  @Environment(Store.self) private var store
  @State private var adding: Meal?
  @State private var editing: DiaryEntry?
  @State private var copy = false
  var body: some View {
    let day = store.day
    let dayEntries = store.state.entries(on: day)
    let byMeal = Dictionary(grouping: dayEntries, by: \.mealID)
    List {
      Section {
        DayPicker()
      }
      ForEach(store.state.meals.filter { !$0.hidden || byMeal[$0.id] != nil }) { meal in
        Section {
          let entries = byMeal[meal.id] ?? []
          ForEach(entries) { entry in
            Button {
              editing = entry
            } label: {
              HStack {
                VStack(alignment: .leading, spacing: 5) {
                  Text(entry.food.name).font(.subheadline.weight(.medium))
                  Text("\(number(entry.amount)) \(entry.food.basis.label)").font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(number(entry.total[.energy],digits:0)) kcal").font(.subheadline)
                  .monospacedDigit()
              }.foregroundStyle(.primary)
            }.swipeActions {
              Button("Elimina", role: .destructive) { Task { await store.remove([entry]) } }
            }.contextMenu {
              Button("Duplica") {
                Task { await store.update { $0.entries.append(entry.copied(to: entry.day)) } }
              }
              Button("Preferito") {
                Task { await store.update { $0.favorites.insert(entry.food.id) } }
              }
            }
          }
          if !meal.hidden {
            Button {
              adding = meal
            } label: {
              Label("Aggiungi alimento", systemImage: "plus.circle.fill")
            }.accessibilityIdentifier("add-\(meal.name)")
          }
        } header: {
          HStack {
            Label(meal.name, systemImage: meal.icon)
            Spacer()
            if let items = byMeal[meal.id] {
              let totals = Nutrients.sum(items.map(\.total))
              if let energy = totals[.energy] {
                Text("\(number(energy, digits: 0)) kcal\(totals.partial.contains(Nutrient.energy.rawValue) ? " · parziali" : "")")
                  .monospacedDigit()
              }
            }
          }
        }
      }
      Section {
        Toggle(
          "Ho registrato tutta la giornata",
          isOn: Binding(
            get: { store.state.completeDays.contains(day.rawValue) },
            set: { value in
              Task {
                await store.update {
                  if value {
                    $0.completeDays.insert(day.rawValue)
                  } else {
                    $0.completeDays.remove(day.rawValue)
                  }
                }
              }
            }))
        Text(
          "Usato nell’analisi: una giornata incompleta non viene trattata come un giorno a zero calorie."
        ).font(.caption).foregroundStyle(.secondary)
      }
      if !store.deleted.isEmpty {
        Section {
          Button("Annulla eliminazione (\(store.deleted.count))") { Task { await store.undo() } }
        }
      }
    }.navigationTitle("Diario").toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Menu {
          NavigationLink("Obiettivi del giorno") { GoalsView(forDay: day) }
          NavigationLink("Gestisci pasti") { MealsView() }
          Button("Copia giornata") { copy = true }
        } label: {
          Image(systemName: "ellipsis.circle").accessibilityLabel("Opzioni del diario")
        }
      }
    }.sheet(item: $adding) { meal in
      NavigationStack { FoodSearchView(mealID: meal.id, date: store.date) }
    }
    .sheet(item: $editing) { entry in
      NavigationStack { EntryEditor(entry: entry, initialDate: store.date) }
    }
    .sheet(isPresented: $copy) { NavigationStack { CopyDayView(source: store.day) } }
  }
}
struct EntryEditor: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @State var entry: DiaryEntry
  @State private var amount = ""
  @State private var date: Date
  @State private var changeDate = false

  init(entry: DiaryEntry, initialDate: Date) {
    _entry = State(initialValue: entry)
    _date = State(initialValue: initialDate)
  }

  var body: some View {
    Form {
      Section {
        Text(entry.food.name).font(.headline)
        TextField("Quantità", text: $amount).keyboardType(.decimalPad)
        Text(entry.food.basis.label).foregroundStyle(.secondary)
        Picker("Pasto", selection: $entry.mealID) {
          ForEach(store.state.meals) { Text($0.name).tag($0.id) }
        }
        Toggle("Sposta a un’altra data", isOn: $changeDate)
        if changeDate { DatePicker("Data", selection: $date, displayedComponents: .date) }
      }
      Section {
        DisclosureGroup("Valori ricalcolati") { NutrientRows(nutrients: preview) }
      }
      Section {
        Button("Elimina alimento", role: .destructive) {
          Task {
            if await store.remove([entry]) { dismiss() }
          }
        }
      }
    }.navigationTitle("Modifica alimento").toolbar {
      ToolbarItem(placement: .cancellationAction) { Button("Annulla") { dismiss() } }
      ToolbarItem(placement: .confirmationAction) {
        Button("Salva") { save() }.disabled(NumericInput.parse(amount).map { $0 <= 0 } ?? true)
      }
    }.onAppear { amount = String(entry.amount) }
  }
  var preview: Nutrients {
    (try? entry.food.nutrition(for: NumericInput.parse(amount) ?? 0)) ?? Nutrients()
  }
  func save() {
    guard let amount = NumericInput.parse(amount) else { return }
    Task {
      var copy = entry
      do {
        try copy.setAmount(amount)
        if changeDate { copy.day = LocalDay(date) }
        let saved = copy
        if await store.update({ s in
          guard let i = s.entries.firstIndex(where: { $0.id == saved.id }) else {
            throw FormaError.invalid("Voce non trovata.")
          }
          s.entries[i] = saved
        }) {
          dismiss()
        }
      } catch { store.error = error.localizedDescription }
    }
  }
}
struct CopyDayView: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  var source: LocalDay
  @State private var target = Date()
  @State private var meal: UUID?
  var body: some View {
    Form {
      Section {
        Text("Da \(source.rawValue)")
        DatePicker("A", selection: $target, displayedComponents: .date)
        Picker("Pasti", selection: $meal) {
          Text("Tutti").tag(UUID?.none)
          ForEach(store.state.meals) { Text($0.name).tag(Optional($0.id)) }
        }
      } footer: {
        Text("Aggiunge copie agli alimenti già presenti. Non sostituisce la giornata.")
      }
      Button("Copia alimenti") {
        Task {
          if await store.update({ $0.copyDay(source, to: LocalDay(target), mealID: meal) }) {
            dismiss()
          }
        }
      }.disabled(LocalDay(target) == source)
    }.navigationTitle("Copia giornata").toolbar {
      ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { dismiss() } }
    }
  }
}
struct MealsView: View {
  @Environment(Store.self) private var store
  @State private var name = ""
  var body: some View {
    List {
      Section {
        ForEach(store.state.meals) { meal in
          NavigationLink {
            MealEditor(meal: meal)
          } label: {
            Label(meal.name + (meal.hidden ? " · nascosto" : ""), systemImage: meal.icon)
          }
        }.onMove { from, to in
          Task { await store.update { $0.meals.move(fromOffsets: from, toOffset: to) } }
        }
      }
      Section("Nuovo pasto") {
        TextField("Es. Spuntino pomeridiano", text: $name)
        Button("Crea pasto") {
          let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
          Task { if await store.update({ $0.meals.append(Meal(name: value)) }) { name = "" } }
        }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }.navigationTitle("I tuoi pasti").toolbar { EditButton() }
  }
}
struct MealEditor: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @State var meal: Meal
  @State private var deleting = false
  var body: some View {
    Form {
      TextField("Nome", text: $meal.name)
      Toggle("Nascondi dai nuovi inserimenti", isOn: $meal.hidden)
      Picker("Icona", selection: $meal.icon) {
        ForEach(
          [
            "fork.knife", "sunrise.fill", "sun.max.fill", "moon.stars.fill", "cup.and.saucer.fill",
            "bolt.fill",
          ], id: \.self
        ) { Label($0, systemImage: $0).tag($0) }
      }
      Button("Salva") {
        Task {
          if await store.update({ s in
            guard let i = s.meals.firstIndex(where: { $0.id == meal.id }) else { return }
            s.meals[i] = meal
            guard s.meals.contains(where: { !$0.hidden }) else {
              throw FormaError.invalid("Mantieni almeno un pasto visibile.")
            }
          }) {
            dismiss()
          }
        }
      }.disabled(meal.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      Button("Elimina e sposta gli alimenti…", role: .destructive) { deleting = true }.disabled(
        store.state.meals.count < 2)
    }.navigationTitle("Modifica pasto").confirmationDialog(
      "Sposta tutti gli alimenti storici in:", isPresented: $deleting, titleVisibility: .visible
    ) {
      ForEach(store.state.meals.filter { $0.id != meal.id }) { other in
        Button(other.name) {
          Task {
            if await store.update({ try $0.removeMeal(meal.id, movingTo: other.id) }) { dismiss() }
          }
        }
      }
    }
  }

}
