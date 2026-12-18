import FormaCore
import SwiftUI

struct PlanDraft: Hashable {
  let name: String
  let intent: NutritionIntent?
  let estimate: GoalPlanner.Estimate?
}

struct PlanSetup: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @State private var name = ""
  @State private var intent: NutritionIntent?
  @State private var activity: GoalPlanner.Activity?
  @State private var coefficient: GoalPlanner.Coefficient?
  @State private var age = ""
  @State private var height = ""
  @State private var weight = ""
  @State private var path: [Step] = []
  @State private var started = false
  private enum Step: Hashable {
    case priorities
    case measurements(NutritionIntent, GoalPlanner.Activity)
    case review(PlanDraft)
  }

  private func manualPlan() {
    path.append(.review(PlanDraft(name: name, intent: nil, estimate: nil)))
  }

  var body: some View {
    NavigationStack(path: $path) {
      welcome
        .navigationTitle(store.state.onboarded ? "Ricalcola obiettivi" : "Benvenuto")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          if store.state.onboarded {
            ToolbarItem(placement: .cancellationAction) { Button("Annulla") { dismiss() } }
          }
        }
        .navigationDestination(for: Step.self) { step in
          switch step {
          case .priorities: priorities
          case .measurements(let target, let level):
            measurements(target: target, level: level)
          case .review(let plan):
            GoalsView(draft: plan, onConfirm: { dismiss() })
          }
        }
    }
    .onAppear {
      guard !started else { return }
      started = true
      name = store.state.name
      intent = store.state.intent
    }
  }

  private var welcome: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        VStack(alignment: .leading, spacing: 14) {
          Label("FORMA", systemImage: "leaf.fill")
            .font(.subheadline.bold()).tracking(2).foregroundStyle(Theme.lime)
          Text("Il tuo diario,\nil tuo ritmo.")
            .font(.system(.largeTitle, design: .rounded, weight: .bold))
          Text("Scegli un obiettivo e scopri una stima delle calorie e dei macronutrienti. Potrai cambiare tutto, in qualsiasi momento.")
            .fixedSize(horizontal: false, vertical: true)
        }.foregroundStyle(.white).padding(24).frame(maxWidth: .infinity, alignment: .leading)
          .background(LinearGradient(colors: [Color(red: 0.06, green: 0.22, blue: 0.17), Theme.ink],
                                     startPoint: .topLeading, endPoint: .bottomTrailing),
                      in: RoundedRectangle(cornerRadius: 28))
        VStack(alignment: .leading, spacing: 8) {
          Text("Come vuoi che ti chiami?").font(.headline)
          TextField("Nome o soprannome (facoltativo)", text: $name)
            .textContentType(.nickname).submitLabel(.done).accessibilityIdentifier("plan-name")
            .padding(14).background(Color(uiColor: .secondarySystemGroupedBackground),
                                    in: RoundedRectangle(cornerRadius: 14))
        }
        PrimaryButton(title: "Crea il mio piano", icon: "arrow.right") {
          path.append(.priorities)
        }.accessibilityIdentifier("plan-guided")
        Button { manualPlan() } label: {
          Label("Ho già un piano", systemImage: "slider.horizontal.3")
            .font(.headline).frame(maxWidth: .infinity, minHeight: 48)
        }.buttonStyle(.bordered).tint(.primary).accessibilityIdentifier("plan-manual")
        Text("Puoi inserire i tuoi obiettivi a mano senza fornire dati fisici. Nessun account richiesto.")
          .font(.footnote).foregroundStyle(.secondary)
#if !FORMA_PERSONALE
        if !store.state.onboarded {
          NavigationLink("Recupera Forma da iCloud") { CloudSyncView() }.padding(.vertical, 8)
        }
#endif
      }.frame(maxWidth: 560).padding(20).frame(maxWidth: .infinity)
    }.background(Color(uiColor: .systemGroupedBackground)).scrollDismissesKeyboard(.immediately)
  }

  private var priorities: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        ProgressView(value: 1, total: 3).accessibilityLabel("Passaggio 1 di 3")
        Text("Qual è il tuo obiettivo?").font(.title2.bold())
        ForEach(NutritionIntent.allCases, id: \.self) { item in
          choice(item.title, detail: nil, selected: item == intent) { intent = item }
            .accessibilityIdentifier("intent-\(item.rawValue)")
        }
        Text("Quanto ti muovi?").font(.title2.bold()).padding(.top, 8)
        Text("Considera tutta la settimana, incluso il lavoro e gli spostamenti.")
          .foregroundStyle(.secondary)
        ForEach(GoalPlanner.Activity.allCases, id: \.self) { item in
          let label = activityLabel(item)
          choice(label.0, detail: label.1, selected: item == activity) { activity = item }
            .accessibilityIdentifier("activity-\(item.rawValue)")
        }
        PrimaryButton(title: "Continua", icon: "arrow.right") {
          if let intent, let activity { path.append(.measurements(intent, activity)) }
        }
          .disabled(intent == nil || activity == nil)
          .opacity(intent == nil || activity == nil ? 0.45 : 1)
      }.frame(maxWidth: 560).padding(20).frame(maxWidth: .infinity)
    }.background(Color(uiColor: .systemGroupedBackground)).navigationTitle("Le tue abitudini")
  }

  private func activityLabel(_ activity: GoalPlanner.Activity) -> (String, String) {
    switch activity {
    case .low: ("Bassa", "Molte ore seduto e poco movimento")
    case .light: ("Leggera", "Passeggiate frequenti o allenamenti leggeri")
    case .moderate: ("Moderata", "Giornate attive e allenamenti regolari")
    case .high: ("Intensa", "Lavoro fisico o sport impegnativo quasi ogni giorno")
    }
  }

  private func choice(_ label: String, detail: String?, selected: Bool,
                      action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack {
        VStack(alignment: .leading, spacing: 4) {
          Text(label).font(.headline)
          if let detail { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
        }.fixedSize(horizontal: false, vertical: true)
        Spacer()
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
          .foregroundStyle(selected ? Color.green : Color.secondary).accessibilityHidden(true)
      }.padding(16).contentShape(Rectangle()).background(Color(uiColor: .secondarySystemGroupedBackground),
                               in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(selected ? Color.green : .clear, lineWidth: 2))
    }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
  }

  private func measurements(target: NutritionIntent, level: GoalPlanner.Activity) -> some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        ProgressView(value: 2, total: 3).accessibilityLabel("Passaggio 2 di 3")
        Text("Coefficiente della formula").font(.title2.bold())
        Text("La formula Mifflin–St Jeor usa due coefficienti basati sul sesso. Forma usa le tue risposte solo per la stima.")
          .font(.subheadline).foregroundStyle(.secondary)
        choice("Femminile", detail: nil, selected: coefficient == .female) { coefficient = .female }
          .accessibilityIdentifier("plan-female")
        choice("Maschile", detail: nil, selected: coefficient == .male) { coefficient = .male }
          .accessibilityIdentifier("plan-male")
        Card {
          input("Età", "anni", $age, "age")
          Divider()
          input("Altezza", "cm", $height, "height")
          Divider()
          input("Peso", "kg", $weight, "weight")
        }
        Text("Stima per adulti dai 19 ai 78 anni. In gravidanza, allattamento, in presenza di disturbi alimentari o esigenze cliniche, usa un piano concordato con un professionista.")
          .font(.footnote).foregroundStyle(.secondary)
        Button("Inserisci un piano a mano") { manualPlan() }.frame(minHeight: 44)
        PrimaryButton(title: "Mostra la stima", icon: "chart.pie.fill") {
          calculate(intent: target, activity: level)
        }
      }.frame(maxWidth: 560).padding(20).frame(maxWidth: .infinity)
    }.background(Color(uiColor: .systemGroupedBackground))
      .navigationTitle("I tuoi dati").scrollDismissesKeyboard(.immediately)
  }

  private func input(_ title: String, _ unit: String, _ value: Binding<String>, _ id: String) -> some View {
    HStack {
      Text(title)
      TextField(title, text: value).multilineTextAlignment(.trailing)
        .keyboardType(id == "age" ? .numberPad : .decimalPad).accessibilityIdentifier("plan-\(id)")
      Text(unit).foregroundStyle(.secondary)
    }
  }

  private func calculate(intent: NutritionIntent, activity: GoalPlanner.Activity) {
    guard let coefficient else {
      store.error = "Seleziona un coefficiente della formula o scegli il piano manuale."
      return
    }
    guard let years = Int(age.trimmingCharacters(in: .whitespacesAndNewlines)) else {
      store.error = "Inserisci l’età in anni interi."
      return
    }
    guard let cm = NumericInput.parse(height) else {
      store.error = "Inserisci l’altezza in centimetri."
      return
    }
    guard let kg = NumericInput.parse(weight) else {
      store.error = "Inserisci il peso in chilogrammi."
      return
    }
    do {
      let estimate = try GoalPlanner.estimate(age: years, heightCM: cm, weightKG: kg,
        coefficient: coefficient, activity: activity, intent: intent, preserving: store.state.goals)
      path.append(.review(PlanDraft(name: name, intent: intent, estimate: estimate)))
    } catch { store.error = error.localizedDescription }
  }
}
