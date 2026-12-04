import FormaCore
import SwiftUI

struct RecipesView: View {
  @Environment(Store.self) private var store
  var body: some View {
    List {
      if store.state.recipes.isEmpty {
        EmptyHint(
          title: "Le tue ricette",
          detail: "Aggiungi gli ingredienti una volta. Registra una porzione quando vuoi.",
          icon: "frying.pan")
      }
      ForEach(store.state.recipes) { recipe in
        NavigationLink {
          RecipeEditor(recipe: recipe)
        } label: {
          VStack(alignment: .leading) {
            Text(recipe.name).font(.headline)
            Text("\(recipe.ingredients.count) ingredienti · \(number(recipe.servings)) porzioni")
              .font(.caption).foregroundStyle(.secondary)
          }
        }.swipeActions {
          Button("Elimina", role: .destructive) {
            Task { await store.update { $0.recipes.removeAll { $0.id == recipe.id } } }
          }
        }.contextMenu {
          Button("Duplica") {
            var copy = recipe
            copy.id = UUID()
            copy.name += " · copia"
            let saved = copy
            Task { await store.update { $0.recipes.append(saved) } }
          }
        }
      }
    }.navigationTitle("Ricette").toolbar {
      NavigationLink {
        RecipeEditor(recipe: Recipe(name: "", ingredients: [], servings: 1))
      } label: {
        Image(systemName: "plus")
      }.accessibilityLabel("Crea ricetta")
    }
  }
}
struct RecipeEditor: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @State var recipe: Recipe
  @State private var adding = false
  @State private var servings = "1"
  @State private var grams = ""
  @State private var editingIngredient: RecipeIngredient?
  var body: some View {
    Form {
      Section("Ricetta") {
        TextField("Nome", text: $recipe.name)
        HStack {
          Text("Porzioni")
          TextField("1", text: $servings).keyboardType(.decimalPad).multilineTextAlignment(
            .trailing)
        }
        HStack {
          Text("Peso finale (g)")
          TextField("Facoltativo", text: $grams).keyboardType(.decimalPad).multilineTextAlignment(
            .trailing)
        }
      }
      Section("Ingredienti") {
        ForEach(recipe.ingredients) { item in
          Button {
            editingIngredient = item
          } label: {
            HStack {
              Text(item.food.name)
              Spacer()
              Text("\(number(item.amount)) \(item.food.basis.label)").foregroundStyle(.secondary)
            }
          }
        }.onDelete { recipe.ingredients.remove(atOffsets: $0) }.onMove {
          recipe.ingredients.move(fromOffsets: $0, toOffset: $1)
        }
        Button {
          adding = true
        } label: {
          Label("Aggiungi ingrediente", systemImage: "plus")
        }
      }
      if let food = try? prepared().food() {
        Section("\(number(food.referenceAmount)) \(food.basis.label) di ricetta") {
          NutrientRows(nutrients: food.nutrients)
        }
      }
      Section {
        Text(
          "Il peso finale distribuisce i nutrienti degli ingredienti sul preparato. Non stima perdite di vitamine o grassi scartati. Le modifiche non alterano i pasti già registrati."
        ).font(.caption).foregroundStyle(.secondary)
      }
    }.navigationTitle(recipe.name.isEmpty ? "Nuova ricetta" : recipe.name)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) { Button("Salva") { save() } }
        ToolbarItem(placement: .topBarLeading) { EditButton() }
      }
      .onAppear {
        servings = String(recipe.servings)
        grams = recipe.yieldGrams.map { String($0) } ?? ""
      }
      .sheet(isPresented: $adding) {
        NavigationStack {
          FoodSearchView(
            mealID: store.state.meals.first(where: { !$0.hidden })!.id, date: store.date,
            onPick: { food, quantity in
              recipe.ingredients.append(RecipeIngredient(food: food, amount: quantity))
            })
        }
      }
      .sheet(item: $editingIngredient) { item in
        IngredientEditor(item: item) { updated in
          if let i = recipe.ingredients.firstIndex(where: { $0.id == updated.id }) {
            recipe.ingredients[i] = updated
          }
        }
      }
  }
  func prepared() throws -> Recipe {
    var r = recipe
    guard let s = NumericInput.parse(servings), s > 0 else {
      throw FormaError.invalid("Numero di porzioni non valido.")
    }
    r.servings = s
    if grams.isEmpty {
      r.yieldGrams = nil
    } else {
      guard let g = NumericInput.parse(grams), g > 0 else {
        throw FormaError.invalid("Peso finale non valido.")
      }
      r.yieldGrams = g
    }
    return r
  }
  func save() {
    do {
      let r = try prepared()
      _ = try r.food()
      Task {
        if await store.update({ s in
          if let i = s.recipes.firstIndex(where: { $0.id == r.id }) {
            s.recipes[i] = r
          } else {
            s.recipes.append(r)
          }
        }) {
          dismiss()
        }
      }
    } catch { store.error = error.localizedDescription }
  }
}
struct IngredientEditor: View {
  @Environment(\.dismiss) private var dismiss
  var item: RecipeIngredient
  var onSave: (RecipeIngredient) -> Void
  @State private var amount = ""
  var body: some View {
    NavigationStack {
      Form {
        Text(item.food.name)
        TextField("Quantità in \(item.food.basis.label)", text: $amount).keyboardType(.decimalPad)
      }.navigationTitle("Ingrediente").toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Salva") {
            if let value = NumericInput.parse(amount), value > 0 {
              var copy = item
              copy.amount = value
              onSave(copy)
              dismiss()
            }
          }.disabled(NumericInput.parse(amount).map { $0 > 0 } != true)
        }
        ToolbarItem(placement: .cancellationAction) { Button("Annulla") { dismiss() } }
      }.onAppear { amount = String(item.amount) }
    }
  }
}
