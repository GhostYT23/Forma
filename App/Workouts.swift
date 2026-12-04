import Charts
import FormaCore
import SwiftUI

struct WorkoutsView: View {
  @Environment(Store.self) private var store
  @State private var selected: UUID?
  @State private var deleting: UUID?
  var body: some View {
    List {
      Section {
        Button {
          start(Workout(name: "Allenamento"))
        } label: {
          Label("Inizia allenamento libero", systemImage: "play.circle.fill")
        }.disabled(store.state.workouts.contains { $0.end == nil })
      }
      let active = store.state.workouts.filter { $0.end == nil }
      if !active.isEmpty {
        Section("In corso") {
          ForEach(active) { w in
            Button {
              selected = w.id
            } label: {
              workoutRow(w)
            }
          }
        }
      }
      Section("Le tue schede") {
        if store.state.routines.isEmpty {
          Text("Alla fine di un allenamento puoi salvarlo come scheda.").foregroundStyle(.secondary)
        }
        ForEach(store.state.routines) { r in
          Button {
            start(r.start())
          } label: {
            VStack(alignment: .leading) {
              Text(r.name).font(.headline)
              Text("\(r.exercises.count) esercizi · tocca per iniziare").font(.caption)
                .foregroundStyle(.secondary)
            }
          }.disabled(!active.isEmpty).swipeActions {
            Button("Elimina", role: .destructive) {
              Task { await store.update { $0.routines.removeAll { $0.id == r.id } } }
            }
          }
        }
      }
      Section("Storico") {
        if store.state.workouts.filter({ $0.end != nil }).isEmpty {
          Text("Il tuo prossimo allenamento inizia da qui.").foregroundStyle(.secondary)
        }
        ForEach(store.state.workouts.filter { $0.end != nil }.sorted { $0.start > $1.start }) { w in
          Button {
            selected = w.id
          } label: {
            workoutRow(w)
          }.swipeActions { Button("Elimina", role: .destructive) { deleting = w.id } }
        }
      }
      Section { NavigationLink("Progressi per esercizio") { ExerciseHistoryList() } }
    }.navigationTitle("Allenamenti").navigationDestination(item: $selected) { WorkoutView(id: $0) }
      .confirmationDialog(
        "Eliminare l’allenamento?",
        isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
        titleVisibility: .visible
      ) {
        Button("Elimina", role: .destructive) {
          if let id = deleting {
            Task { await store.update { $0.workouts.removeAll { $0.id == id } } }
          }
        }
      }
  }
  func workoutRow(_ w: Workout) -> some View {
    HStack {
      Image(systemName: "dumbbell.fill").foregroundStyle(.green).padding(.trailing, 6)
      VStack(alignment: .leading, spacing: 5) {
        Text(w.name).font(.headline)
        Text(w.start.formatted(date: .abbreviated, time: .shortened)).font(.caption)
          .foregroundStyle(.secondary)
      }
      Spacer()
      VStack(alignment: .trailing) {
        Text("\(w.completedSets) serie")
        Text("\(number(w.volume,digits:0)) kg·rep").font(.caption).foregroundStyle(.secondary)
      }
    }.foregroundStyle(.primary)
  }
  func start(_ w: Workout) {
    Task {
      if await store.update({ s in
        guard !s.workouts.contains(where: { $0.end == nil }) else {
          throw FormaError.invalid("Termina prima l’allenamento in corso.")
        }
        s.workouts.append(w)
      }) {
        selected = w.id
      }
    }
  }
}
struct WorkoutView: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  var id: UUID
  @State private var addExercise = false
  @State private var setEditor: SetRoute?
  @State private var rename = false
  @State private var newName = ""
  @State private var savedRoutine = false
  @State private var cancel = false
  var workout: Workout? { store.state.workouts.first { $0.id == id } }
  var body: some View {
    Group {
      if let w = workout {
        let previousSets = w.previousSets(in: store.state.workouts)
        List {
          Section {
            HStack {
              Label("Serie completate", systemImage: "checkmark.circle")
              Spacer()
              Text("\(w.completedSets)")
            }
            HStack {
              Text("Volume esterno")
              Spacer()
              Text("\(number(w.volume,digits:0)) kg·rep")
            }
            if let end = w.end {
              Text("Durata: \(max(0,Int(end.timeIntervalSince(w.start)/60))) min").foregroundStyle(
                .secondary)
            } else {
              TimelineView(.periodic(from: w.start, by: 60)) { context in
                Text(
                  "Tempo trascorso: \(max(0,Int(context.date.timeIntervalSince(w.start)/60))) min"
                ).foregroundStyle(.secondary)
              }
            }
          }
          if let rest = w.restUntil, w.end == nil {
            Section("Recupero") {
              TimelineView(.periodic(from: .now, by: 1)) { context in
                let seconds = max(0, Int(ceil(rest.timeIntervalSince(context.date))))
                Text(
                  seconds > 0
                    ? "\(seconds/60):\(String(format:"%02d",seconds%60))" : "Recupero terminato"
                ).font(.largeTitle.monospacedDigit().bold())
              }
              Button("Ferma timer") { edit { $0.restUntil = nil } }
            }
          }
          ForEach(w.exercises) { item in
            Section {
              if let previous = previousSets[item.exercise.id] {
                Text("Ultima volta: \(number(previous.kg)) kg × \(previous.reps)").font(.caption)
                  .foregroundStyle(.secondary)
              }
              ForEach(Array(item.sets.enumerated()), id: \.element.id) { index, set in
                HStack {
                  Button {
                    setEditor = SetRoute(exercise: item.id, set: set)
                  } label: {
                    HStack {
                      Text("\(index+1)").foregroundStyle(.secondary).frame(width: 20)
                      VStack(alignment: .leading) {
                        Text("\(number(set.kg)) kg × \(set.reps)").font(.headline)
                        Text(set.kind.rawValue + (set.rir.map { " · RIR \($0)" } ?? "")).font(
                          .caption
                        ).foregroundStyle(.secondary)
                      }
                    }
                  }.foregroundStyle(.primary)
                  Spacer()
                  Button {
                    edit { w in
                      guard let i = w.exercises.firstIndex(where: { $0.id == item.id }),
                        let j = w.exercises[i].sets.firstIndex(where: { $0.id == set.id })
                      else { return }
                      w.exercises[i].sets[j].completed.toggle()
                      if w.exercises[i].sets[j].completed && w.end == nil {
                        w.restUntil = Date().addingTimeInterval(90)
                      }
                    }
                  } label: {
                    Image(systemName: set.completed ? "checkmark.circle.fill" : "circle").font(
                      .title2
                    ).foregroundStyle(set.completed ? .green : .secondary)
                  }.buttonStyle(.borderless).accessibilityLabel(
                    set.completed ? "Segna serie da fare" : "Completa serie")
                }.swipeActions {
                  Button("Elimina", role: .destructive) {
                    edit {
                      guard let i = $0.exercises.firstIndex(where: { $0.id == item.id }) else {
                        return
                      }
                      $0.exercises[i].sets.removeAll { $0.id == set.id }
                    }
                  }
                }
              }
              Button("Aggiungi serie") {
                let last = item.sets.last
                setEditor = SetRoute(
                  exercise: item.id, set: WorkoutSet(kg: last?.kg ?? 0, reps: last?.reps ?? 8))
              }
              Menu("Azioni esercizio") {
                Button("Sposta prima") {
                  edit { w in
                    if let i = w.exercises.firstIndex(where: { $0.id == item.id }), i > 0 {
                      w.exercises.swapAt(i, i - 1)
                    }
                  }
                }
                Button("Sposta dopo") {
                  edit { w in
                    if let i = w.exercises.firstIndex(where: { $0.id == item.id }),
                      i < w.exercises.count - 1
                    {
                      w.exercises.swapAt(i, i + 1)
                    }
                  }
                }
                Button("Rimuovi esercizio", role: .destructive) {
                  edit { $0.exercises.removeAll { $0.id == item.id } }
                }
              }
            } header: {
              Text(item.exercise.name)
            }
          }
          Section {
            Button {
              addExercise = true
            } label: {
              Label("Aggiungi esercizio", systemImage: "plus")
            }
            Button("Salva come scheda") {
              Task {
                if await store.update({
                  $0.routines.append(Routine(name: w.name, exercises: w.exercises))
                }) {
                  savedRoutine = true
                }
              }
            }.disabled(w.exercises.isEmpty)
          }
          if w.end == nil {
            Section {
              Button("Termina allenamento") {
                edit {
                  $0.end = Date()
                  $0.restUntil = nil
                }
              }.disabled(w.completedSets == 0)
              Button("Annulla allenamento", role: .destructive) { cancel = true }
            }
          }
          Section {
            Text(
              "Carichi in kg esterni: 0 = corpo libero, negativo = assistenza. Il volume esclude assistenza e riscaldamento. Il peso corporeo non viene aggiunto automaticamente."
            ).font(.caption).foregroundStyle(.secondary)
          }
        }.navigationTitle(w.name).toolbar {
          Button("Rinomina") {
            newName = w.name
            rename = true
          }
        }
      } else {
        EmptyHint(title: "Allenamento non trovato", detail: "Torna allo storico.", icon: "dumbbell")
      }
    }
    .sheet(isPresented: $addExercise) {
      NavigationStack {
        ExercisePicker { exercise in
          edit { w in
            let old = store.state.workouts.filter { $0.id != w.id && $0.end != nil }.sorted {
              $0.start > $1.start
            }.flatMap(\.exercises).first { $0.exercise.id == exercise.id }
            let sets =
              old?.sets.map { old in
                var s = old
                s.id = UUID()
                s.completed = false
                return s
              } ?? [WorkoutSet()]
            w.exercises.append(WorkoutExercise(exercise: exercise, sets: sets))
          }
          addExercise = false
        }
      }
    }
    .sheet(item: $setEditor) { route in
      NavigationStack {
        WorkoutSetEditor(set: route.set) { updated in
          edit { w in
            guard let i = w.exercises.firstIndex(where: { $0.id == route.exercise }) else { return }
            if let j = w.exercises[i].sets.firstIndex(where: { $0.id == updated.id }) {
              w.exercises[i].sets[j] = updated
            } else {
              w.exercises[i].sets.append(updated)
            }
          }
        }
      }
    }
    .alert("Nome allenamento", isPresented: $rename) {
      TextField("Nome", text: $newName)
      Button("Salva") {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { edit { $0.name = name } }
      }
      Button("Annulla", role: .cancel) {}
    }
    .alert("Scheda salvata", isPresented: $savedRoutine) { Button("OK") {} }
    .confirmationDialog(
      "Annullare ed eliminare questa sessione?", isPresented: $cancel, titleVisibility: .visible
    ) {
      Button("Elimina sessione", role: .destructive) {
        Task { if await store.update({ $0.workouts.removeAll { $0.id == id } }) { dismiss() } }
      }
    }
  }
  func edit(_ change: @escaping (inout Workout) -> Void) {
    Task {
      await store.update { s in
        guard let i = s.workouts.firstIndex(where: { $0.id == id }) else { return }
        change(&s.workouts[i])
      }
    }
  }

}
struct SetRoute: Identifiable {
  let exercise: UUID
  let set: WorkoutSet
  var id: UUID { self.set.id }
}
struct WorkoutSetEditor: View {
  @Environment(\.dismiss) private var dismiss
  @State var set: WorkoutSet
  var onSave: (WorkoutSet) -> Void
  @State private var kg = ""
  @State private var reps = ""
  @State private var rir = ""
  var body: some View {
    Form {
      TextField("Carico esterno kg", text: $kg).keyboardType(.numbersAndPunctuation)
      TextField("Ripetizioni", text: $reps).keyboardType(.numberPad)
      Picker("Tipo", selection: $set.kind) {
        ForEach(SetKind.allCases, id: \.self) { Text($0.rawValue) }
      }
      TextField("RIR facoltativo (0–10)", text: $rir).keyboardType(.numberPad)
      Toggle("Completata", isOn: $set.completed)
    }.navigationTitle("Serie").toolbar {
      ToolbarItem(placement: .confirmationAction) {
        Button("Salva") {
          if let s = prepared {
            onSave(s)
            dismiss()
          }
        }.disabled(prepared == nil)
      }
      ToolbarItem(placement: .cancellationAction) { Button("Annulla") { dismiss() } }
    }.onAppear {
      kg = String(set.kg)
      reps = String(set.reps)
      rir = set.rir.map { String($0) } ?? ""
    }
  }
  var prepared: WorkoutSet? {
    guard let load = NumericInput.parse(kg), let count = Int(reps), count > 0 else { return nil }
    var s = set
    s.kg = load
    s.reps = count
    if !rir.isEmpty {
      guard let value = Int(rir), (0...10).contains(value) else { return nil }
      s.rir = value
    } else {
      s.rir = nil
    }
    return s
  }
}
struct ExercisePicker: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  var onPick: (Exercise) -> Void
  @State private var query = ""
  @State private var name = ""
  @State private var muscle = "Altro"
  var body: some View {
    List {
      ForEach(
        (Exercise.library + store.state.exercises).filter {
          query.isEmpty || Catalog.normalize($0.name).contains(Catalog.normalize(query))
        }
      ) { e in
        Button {
          onPick(e)
        } label: {
          VStack(alignment: .leading) {
            Text(e.name)
            Text(e.muscle).font(.caption).foregroundStyle(.secondary)
          }
        }
      }
      Section("Esercizio personale") {
        TextField("Nome", text: $name)
        TextField("Gruppo muscolare", text: $muscle)
        Button("Crea e aggiungi") {
          let e = Exercise(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines), muscle: muscle)
          Task { if await store.update({ $0.exercises.append(e) }) { onPick(e) } }
        }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }.navigationTitle("Esercizi").searchable(text: $query).toolbar {
      ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { dismiss() } }
    }
  }
}
struct ExerciseHistoryList: View {
  @Environment(Store.self) private var store
  var body: some View {
    List {
      ForEach(Exercise.library + store.state.exercises) { exercise in
        NavigationLink(exercise.name) { ExerciseHistoryView(exercise: exercise) }
      }
    }.navigationTitle("Progressi")
  }
}
struct ExerciseHistoryView: View {
  @Environment(Store.self) private var store
  var exercise: Exercise
  var sessions: [Workout] {
    store.state.workouts.filter {
      $0.end != nil && $0.exercises.contains { $0.exercise.id == exercise.id }
    }.sorted { $0.start < $1.start }
  }
  func sets(_ w: Workout) -> [WorkoutSet] {
    w.exercises.filter { $0.exercise.id == exercise.id }.flatMap(\.sets).filter {
      $0.completed && $0.kind != .warmup
    }
  }
  var body: some View {
    List {
      if sessions.isEmpty {
        EmptyHint(
          title: "Nessuna serie registrata",
          detail: "Completa un allenamento con questo esercizio.", icon: "chart.xyaxis.line")
      } else {
        Section("Carico massimo eseguito") {
          Chart(sessions) { w in
            if let max = sets(w).map(\.kg).max() {
              LineMark(x: .value("Data", w.start), y: .value("kg", max))
              PointMark(x: .value("Data", w.start), y: .value("kg", max))
            }
          }.frame(height: 220).accessibilityLabel("Andamento del carico esterno in chilogrammi")
          Text("Record: \(number(sessions.flatMap{sets($0)}.map(\.kg).max())) kg")
          if let estimate = sessions.flatMap({ sets($0) }).compactMap(\.estimated1RM).max() {
            Text("1RM stimato (Epley, 1–10 reps): \(number(estimate)) kg").font(.caption)
              .foregroundStyle(.secondary)
          }
        }
        ForEach(sessions.reversed()) { w in
          Section(w.start.formatted(date: .abbreviated, time: .omitted)) {
            ForEach(sets(w)) { s in Text("\(number(s.kg)) kg × \(s.reps)") }
          }
        }
      }
    }.navigationTitle(exercise.name)
  }
}
