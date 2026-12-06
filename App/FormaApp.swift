import Combine
import FormaCore
import SwiftUI
import UIKit

@main struct FormaApp: App {
  @State private var store = Store()
  var body: some Scene {
    WindowGroup {
      RootView().environment(store).preferredColorScheme(
        store.state.theme == "dark" ? .dark : store.state.theme == "light" ? .light : nil)
    }
  }
}
struct RootView: View {
  @Environment(\.scenePhase) private var scenePhase
  @Environment(Store.self) private var store
  var body: some View {
    @Bindable var store = store
    Group {
      if let error = store.startupError {
        VStack(spacing: 24) {
          EmptyHint(
            title: "Impossibile aprire Forma", detail: error,
            icon: "externaldrive.badge.exclamationmark")
          Button("Riprova") { Task { await store.start() } }
        }
      } else if !store.ready {
        VStack(spacing: 20) {
          Image(systemName: "leaf.fill").font(.system(size: 48)).foregroundStyle(.green)
          Text("FORMA").font(.largeTitle.weight(.black))
          ProgressView("Preparazione del catalogo…")
        }
      } else if !store.state.onboarded {
        NavigationStack { GoalsView(onboarding: true) }
      } else {
        MainTabs()
      }
    }.task { await store.start() }.tint(.green)
#if !FORMA_PERSONALE
      .onChange(of: scenePhase) { _, phase in
        if phase == .active, store.ready {
          store.refreshWidget()
          store.cloudSync.request(store)
        }
      }
      .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
        if store.ready { store.refreshWidget() }
      }
#endif
      .disabled(store.saving)
      .overlay(alignment: .top) {
        if store.saving {
          ProgressView("Salvataggio…").font(.caption).padding(10).background(
            .regularMaterial, in: Capsule()
          ).padding()
        }
      }
      .alert(
        "Operazione non completata",
        isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })
      ) {
        Button("OK") { store.error = nil }
      } message: {
        Text(store.error ?? "")
      }
  }
}
struct MainTabs: View {
  var body: some View {
    TabView {
      NavigationStack { TodayView() }.tabItem { Label("Oggi", systemImage: "circle.grid.2x2.fill") }
      NavigationStack { DiaryView() }.tabItem { Label("Diario", systemImage: "book.closed.fill") }
      NavigationStack { QuickActionsView() }.tabItem {
        Label("Aggiungi", systemImage: "plus.circle.fill")
      }
      NavigationStack { WorkoutsView() }.tabItem {
        Label("Allenamenti", systemImage: "dumbbell.fill")
      }
      NavigationStack { AnalysisView() }.tabItem {
        Label("Analisi", systemImage: "chart.xyaxis.line")
      }
    }
  }
}
struct TodayView: View {
  @Environment(Store.self) private var store
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var today = Date()
  @State private var addingToMeal: Meal?
  @State private var foodDate = Date()

  var body: some View {
    let day = LocalDay(today)
    let goals = store.state.goals(on: day)
    let entries = store.state.entries(on: day)
    let totals = entries.isEmpty
      ? Nutrients([Nutrient.energy.rawValue: 0, Nutrient.protein.rawValue: 0,
                   Nutrient.carbs.rawValue: 0, Nutrient.fat.rawValue: 0])
      : Nutrients.sum(entries.map(\.total))
    let water = store.state.water.reduce(0.0) { $0 + ($1.day == day ? $1.ml : 0) }
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        Text(today, format: .dateTime.weekday(.wide).day().month(.wide))
          .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
        energyCard(consumed: totals[.energy], goal: goals.energy,
                   partial: totals.partial.contains(Nutrient.energy.rawValue))
        PrimaryButton(title: "Registra un alimento") {
          guard let meal = store.state.meals.first(where: { !$0.hidden }) else {
            store.error = "Attiva un pasto in Impostazioni per registrare un alimento."
            return
          }
          foodDate = Date()
          addingToMeal = meal
        }
        Card {
          Text("Macronutrienti").font(.headline).accessibilityAddTraits(.isHeader)
          MacroRow(nutrients: totals, goals: goals)
          Divider()
          NavigationLink {
            NutrientsView(endDate: today)
          } label: {
            HStack {
              Text("Esplora i nutrienti")
              Spacer()
              Image(systemName: "chevron.right").font(.caption).accessibilityHidden(true)
            }.font(.subheadline.weight(.medium)).frame(minHeight: 44).contentShape(Rectangle())
          }
        }
        Card {
          Label("Idratazione", systemImage: "drop.fill").font(.headline)
            .accessibilityAddTraits(.isHeader)
          Text("\(number(water, digits: 0)) di \(number(goals.water, digits: 0)) ml")
            .font(.title3.weight(.semibold)).monospacedDigit()
            .accessibilityIdentifier("today-water")
          ProgressView(value: min(water, goals.water), total: goals.water)
            .tint(.cyan).accessibilityHidden(true)
          let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
          layout {
            ForEach([200, 250, 500], id: \.self) { ml in
              Button {
                let target = LocalDay(Date())
                Task {
                  await store.update { $0.water.append(WaterEntry(day: target, ml: Double(ml))) }
                }
              } label: {
                Text("+ \(ml) ml").font(.subheadline.weight(.medium))
                  .frame(maxWidth: .infinity, minHeight: 44)
              }.buttonStyle(.bordered)
                .accessibilityLabel("Aggiungi \(ml) millilitri d’acqua")
            }
          }
        }
      }.padding(.horizontal, 20).padding(.bottom, 24)
    }
    .background(Color(uiColor: .systemGroupedBackground))
    .navigationTitle(store.state.name.isEmpty ? "Oggi" : "Ciao, \(store.state.name)")
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        NavigationLink {
          SettingsView()
        } label: {
          Image(systemName: "slider.horizontal.3")
        }.accessibilityLabel("Impostazioni")
      }
    }
    .onAppear { today = Date() }
    .onChange(of: scenePhase) { _, phase in if phase == .active { today = Date() } }
    .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
      today = Date()
    }
    .sheet(item: $addingToMeal) { meal in
      NavigationStack { FoodSearchView(mealID: meal.id, date: foodDate) }
    }
  }

  private func energyCard(consumed: Double?, goal: Double, partial: Bool) -> some View {
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 18))
      : AnyLayout(HStackLayout(spacing: 20))
    return VStack(alignment: .leading, spacing: 16) {
      Label("Energia di oggi", systemImage: "flame.fill")
        .font(.headline).foregroundStyle(Theme.lime).accessibilityAddTraits(.isHeader)
      layout {
        VStack(alignment: .leading, spacing: 3) {
          Text(number(consumed, digits: 0))
            .font(.system(.largeTitle, design: .rounded, weight: .bold)).monospacedDigit()
          Text("di \(number(goal, digits: 0)) kcal").font(.subheadline)
        }.frame(maxWidth: .infinity, alignment: .leading)
          .accessibilityElement(children: .combine)
        let fraction = (consumed ?? 0) / goal
        ZStack {
          Circle().stroke(.white.opacity(0.18), lineWidth: 7)
          if fraction > 0 {
            Circle().trim(from: 0, to: min(1, fraction))
              .stroke(Theme.lime, style: StrokeStyle(lineWidth: 7, lineCap: .round))
              .rotationEffect(.degrees(-90))
          }
          Text(consumed == nil ? "—" : "\(number(fraction * 100, digits: 0))%")
            .font(.headline.monospacedDigit()).minimumScaleFactor(0.65).lineLimit(1).padding(5)
        }.frame(width: 76, height: 76).accessibilityHidden(true)
      }
      if partial {
        Text("Dati incompleti per alcuni alimenti").font(.subheadline)
      } else if let consumed {
        Text(consumed > goal
             ? "\(number(consumed - goal, digits: 0)) kcal oltre l’obiettivo"
             : "\(number(goal - consumed, digits: 0)) kcal rimanenti")
          .font(.subheadline.weight(.medium))
      }
    }
    .foregroundStyle(.white).padding(22)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(red: 0.075, green: 0.20, blue: 0.16), in: RoundedRectangle(cornerRadius: 24))
  }
}
struct QuickActionsView: View {
  @Environment(Store.self) private var store
  @State private var action: String?
  var body: some View {
    List {
      Section("Alimentazione") {
        Button {
          action = "food"
        } label: {
          Label("Cerca un alimento", systemImage: "magnifyingglass")
        }
        Button {
          action = "barcode"
        } label: {
          Label("Scansiona un barcode", systemImage: "barcode.viewfinder")
        }
        NavigationLink {
          CustomFoodView()
        } label: {
          Label("Alimento personale / Quick Add", systemImage: "square.and.pencil")
        }
        NavigationLink {
          RecipesView()
        } label: {
          Label("Ricette", systemImage: "frying.pan")
        }
        NavigationLink {
          WaterView()
        } label: {
          Label("Aggiungi acqua", systemImage: "drop")
        }
      }
      Section("Allenamento e corpo") {
        NavigationLink {
          WorkoutsView()
        } label: {
          Label("Inizia un allenamento", systemImage: "dumbbell")
        }
        NavigationLink {
          BodyView()
        } label: {
          Label("Registra il peso", systemImage: "scalemass")
        }
      }
    }.navigationTitle("Aggiungi").sheet(
      item: Binding(get: { action.map { SheetID(id: $0) } }, set: { action = $0?.id })
    ) { item in
      NavigationStack {
        FoodSearchView(
          mealID: store.state.meals.first(where: { !$0.hidden })!.id, date: store.date,
          openScanner: item.id == "barcode")
      }
    }
  }
}
struct SheetID: Identifiable { let id: String }
