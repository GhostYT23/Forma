import Foundation
import FormaCore
@main struct FoodBench {
 static func main() async throws {
  let catalog = Catalog()
  let clock = ContinuousClock()
  let start = clock.now
  try await catalog.load()
  print("load", start.duration(to:clock.now))
  let queries = ["", "p", "po", "pol", "pollo", "petto di pollo", "ri", "riso", "chiken breast"]
  for i in 0..<18 {
    let a = clock.now
    for q in queries {
      let b = clock.now
      let food = await catalog.search(q)
      if i == 0 { print("item",q,b.duration(to:clock.now)) }
      if i==1 { print("check",q,food.map(\.id).joined(separator:",")) }
    }
    print("batch",a.duration(to:clock.now))
  }
  for q in ["di","patte","caffé","yogrt","watter","milk","chicken","pecorino","suggar","lentichie","prosciuttto","crema di nocciole","grano","banana","c","a","ceci","latte","olio","r","formaggio","œuf","chickn breast","carbonara","rïso","tonnno","12345","carota","gelato","insalata","uovo","mandolra","cioccolatto"] {
    for limit in [1, 15, 80, 500] {
      let food = await catalog.search(q, favorites:["usda:171077"], recent:["usda:171052"],limit:limit)
      print("check",q,limit,food.map(\.id).joined(separator:","))
    }
  }
 }
}
