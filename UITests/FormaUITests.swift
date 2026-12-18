import XCTest

final class FormaUITests: XCTestCase {
  private var app: XCUIApplication!
  override func setUpWithError() throws { continueAfterFailure = false }
  func launch(reset: Bool = true, dark: Bool = false, largeText: Bool = false) {
    app = XCUIApplication()
    app.launchArguments = ["--uitesting"]
    if reset { app.launchArguments.append("--reset-uitests") }
    if dark { app.launchArguments += ["-AppleInterfaceStyle", "Dark"] }
    if largeText {
      app.launchArguments += [
        "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
      ]
    }
    app.launch()
  }
  private func reveal(_ element: XCUIElement) {
    for _ in 0..<12 {
      if element.isHittable { return }
      app.swipeUp()
    }
    XCTAssertTrue(element.isHittable)
  }

  private func enter(_ value: String, in field: String) {
    let input = app.textFields[field]
    reveal(input)
    input.tap()
    input.typeText(value)
  }

  private func confirm() {
    let begin = app.buttons["Inizia con Forma"]
    reveal(begin)
    begin.tap()
    XCTAssertTrue(app.tabBars.buttons["Diario"].waitForExistence(timeout: 10))
  }

  func onboard() {
    XCTAssertTrue(app.navigationBars["Benvenuto"].waitForExistence(timeout: 30))
    let manual = app.buttons["plan-manual"]
    reveal(manual)
    manual.tap()
    XCTAssertTrue(app.navigationBars["Il tuo piano"].waitForExistence(timeout: 5))
    enter("2000", in: "goal-Calorie")
    let calculate = app.buttons["distribute"]
    reveal(calculate)
    calculate.tap()
    confirm()
  }

  func testGuidedSetupAndNamePersist() {
    launch()
    XCTAssertTrue(app.navigationBars["Benvenuto"].waitForExistence(timeout: 30))
    enter("Alex", in: "plan-name")
    let guided = app.buttons["plan-guided"]
    reveal(guided)
    guided.tap()
    XCTAssertTrue(app.buttons["intent-maintain"].waitForExistence(timeout: 5))
    app.buttons["intent-maintain"].tap()
    let activity = app.buttons["activity-light"]
    reveal(activity)
    activity.tap()
    let next = app.buttons["Continua"]
    reveal(next)
    next.tap()
    XCTAssertTrue(app.navigationBars["I tuoi dati"].waitForExistence(timeout: 5))
    let option = app.buttons["plan-female"]
    reveal(option)
    option.tap()
    XCTAssertTrue(option.isSelected, "The coefficient must be selected before entering measurements")
    enter("30", in: "plan-age")
    enter("175", in: "plan-height")
    enter("70", in: "plan-weight")
    let preview = app.buttons["Mostra la stima"]
    reveal(preview)
    preview.tap()
    guard app.navigationBars["Il tuo piano"].waitForExistence(timeout: 10) else {
      XCTFail("No review after entering synthetic data. " + app.debugDescription)
      return
    }
    let estimate = app.descendants(matching: .any).matching(identifier: "plan-estimate").firstMatch
    guard estimate.waitForExistence(timeout: 5) else {
      XCTFail("Missing preview. " + app.debugDescription)
      return
    }
    XCTAssertEqual(estimate.label.filter { $0.isNumber }, "2040")
    XCTAssertEqual(app.textFields["goal-Calorie"].value as? String, "2040.0")
    confirm()
    app.terminate()
    launch(reset: false)
    XCTAssertTrue(app.navigationBars["Ciao, Alex"].waitForExistence(timeout: 30))
  }

  func testOptionalIntegrationsOpenWithoutRequestingPermissions() {
    launch()
    onboard()
    app.buttons["Impostazioni"].tap()
    let health = app.buttons["Salute"]
    for _ in 0..<4 where !health.isHittable { app.swipeUp() }
    health.tap()
    XCTAssertTrue(app.navigationBars["Salute"].waitForExistence(timeout: 5))
    app.navigationBars.buttons.firstMatch.tap()

    let cloud = app.buttons["Sincronizzazione iCloud"]
    for _ in 0..<4 where !cloud.isHittable { app.swipeUp() }
    cloud.tap()
    let toggle = app.switches["Sincronizza con iCloud"]
    XCTAssertTrue(toggle.waitForExistence(timeout: 5))
    XCTAssertEqual(toggle.value as? String, "0")

    app.tabBars.buttons["Aggiungi"].tap()
    app.buttons["Alimento personale / Quick Add"].tap()
    app.buttons["Leggi etichetta nutrizionale"].tap()
    XCTAssertTrue(app.navigationBars["Leggi etichetta"].waitForExistence(timeout: 5))
    app.buttons["Chiudi"].tap()
    XCTAssertTrue(app.textFields["Nome alimento"].exists)
  }

  func testChickenDiaryAndRelaunchPersistence() {
    launch()
    onboard()
    app.tabBars.buttons["Diario"].tap()
    let add = app.buttons["add-Pranzo"]
    XCTAssertTrue(add.waitForExistence(timeout: 5))
    for _ in 0..<4 where !add.isHittable { app.swipeUp() }
    add.tap()
    let search = app.searchFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout: 5))
    search.tap()
    search.typeText("pollo\n")
    let chicken = app.buttons.matching(
      NSPredicate(format: "label CONTAINS %@", "Petto di pollo senza pelle e ossa, crudo")
    ).firstMatch
    XCTAssertTrue(chicken.waitForExistence(timeout: 10))
    chicken.tap()
    let quantity = app.textFields["food-amount"]
    XCTAssertTrue(quantity.waitForExistence(timeout: 5))
    quantity.tap()
    let count = (quantity.value as? String)?.count ?? 3
    quantity.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: count) + "180")
    app.buttons["Aggiungi al pasto"].tap()
    let entry = app.buttons.matching(
      NSPredicate(format: "label CONTAINS %@", "Petto di pollo senza pelle e ossa, crudo")
    ).firstMatch
    XCTAssertTrue(entry.waitForExistence(timeout: 10))
    app.terminate()
    launch(reset: false)
    XCTAssertTrue(app.tabBars.buttons["Diario"].waitForExistence(timeout: 20))
    app.tabBars.buttons["Diario"].tap()
    XCTAssertTrue(entry.waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts.matching(identifier: "216 kcal").firstMatch.exists)
  }
  func testWeekJumpAndTodayWaterUseDifferentDates() {
    launch()
    onboard()
    app.tabBars.buttons["Diario"].tap()
    let today = app.buttons["day-today"]
    app.buttons["day-back-week"].tap()
    XCTAssertTrue(today.waitForExistence(timeout: 3))
    for _ in 0..<6 { app.buttons["day-forward-one"].tap() }
    XCTAssertTrue(today.exists)
    app.buttons["day-forward-one"].tap()
    XCTAssertFalse(today.exists)
    app.buttons["day-back-week"].tap()

    app.tabBars.buttons["Oggi"].tap()
    let addWater = app.buttons["Aggiungi 250 millilitri d’acqua"]
    for _ in 0..<5 where !addWater.isHittable { app.swipeUp() }
    addWater.tap()
    let updated = NSPredicate(format: "label BEGINSWITH %@", "250")
    let total = app.staticTexts["today-water"]
    XCTAssertTrue(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: updated, object: total)],
                                 timeout: 5) == .completed)

    app.tabBars.buttons["Aggiungi"].tap()
    app.buttons["Aggiungi acqua"].tap()
    XCTAssertTrue(today.waitForExistence(timeout: 3))
    XCTAssertFalse(app.staticTexts["250 ml"].exists)
    today.tap()
    XCTAssertTrue(app.staticTexts["250 ml"].waitForExistence(timeout: 3))
  }

  func testNutrientCategoriesRevealDetails() {
    launch()
    onboard()
    app.tabBars.buttons["Analisi"].tap()
    let nutrients = app.buttons["Vitamine, minerali e copertura"]
    for _ in 0..<4 where !nutrients.isHittable { app.swipeUp() }
    nutrients.tap()
    XCTAssertTrue(app.navigationBars["Nutrienti"].waitForExistence(timeout: 5))
    let nutrient = app.buttons["nutrient-b1"]
    XCTAssertFalse(nutrient.exists)
    app.buttons["Vitamine"].tap()
    for _ in 0..<4 where !nutrient.isHittable { app.swipeUp() }
    nutrient.tap()
    XCTAssertTrue(app.navigationBars["Vitamina B1"].waitForExistence(timeout: 3))
    XCTAssertTrue(app.staticTexts["Nessun dato"].exists)
  }

  func testCommercialBarcodeOpensAnExistingProduct() {
    launch()
    onboard()
    app.tabBars.buttons["Aggiungi"].tap()
    app.buttons["Cerca un alimento"].tap()
    let code = app.textFields["barcode-input"]
    XCTAssertTrue(code.waitForExistence(timeout: 5))
    code.tap()
    code.typeText("8000500310427")
    app.buttons["Cerca codice"].tap()
    XCTAssertTrue(app.navigationBars["Dettaglio alimento"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["Nutella B-ready"].exists)
    XCTAssertTrue(app.buttons["Aggiungi al pasto"].exists)
  }

  func testUnknownBarcodeDoesNotCrash() {
    launch()
    onboard()
    app.tabBars.buttons["Aggiungi"].tap()
    app.buttons["Cerca un alimento"].tap()
    let code = app.textFields["barcode-input"]
    XCTAssertTrue(code.waitForExistence(timeout: 5))
    code.tap()
    code.typeText("123")
    app.buttons["Cerca codice"].tap()
    XCTAssertTrue(
      app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "EAN-8")).firstMatch
        .waitForExistence(timeout: 5))
  }
  func testDarkModeAndLargeTextOnboarding() {
    launch(dark: true, largeText: true)
    onboard()
    XCTAssertTrue(app.tabBars.buttons["Oggi"].exists)
    app.tabBars.buttons["Analisi"].tap()
    XCTAssertTrue(app.navigationBars["Analisi"].exists)
  }
}
