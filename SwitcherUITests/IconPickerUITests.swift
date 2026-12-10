import XCTest

/// Значки (SF Symbols і власні символи, за назвою символу): сітка з семи основних і восьмої комірки «…»,
/// яка відкриває «Усі значки». Значок не з основних після вибору показується у восьмій комірці замість «…».
/// Значки шукаються за ідентифікатором з назвою символу (`iconOption_washer`), а не з емодзі, як в емодзі-версії.
final class IconPickerUITests: XCTestCase {
    /// «Позначка» — значок нового перемикача.
    private let check = "checkmark"
    /// «Прання» — не з основних, у розділі «Дім» (другий ряд) — видно на екрані «Усі значки» без прокрутки.
    private let basket = "washer"
    /// «Замок» — основний, і він же є в розділі «Дім».
    private let lock = "lock"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Відкрили екран додавання → одразу обрано бурштиновий колір і «Позначка», а «…» не обрано.
    @MainActor
    func testAddScreenDefaultsToAmberAndCheck() throws {
        let app = XCUIApplication.launchedForTesting()
        openAddScreen(in: app)

        let amber = app.buttons[AccessibilityID.toneOption("amber")]
        XCTAssertTrue(amber.waitForExistence(timeout: uiTimeout), "Немає кольору «Бурштин»")
        XCTAssertTrue(amber.isSelected, "За замовчуванням не обрано колір «Бурштин»")

        let checkCell = app.buttons[AccessibilityID.iconOption(check)]
        XCTAssertTrue(checkCell.waitForExistence(timeout: uiTimeout), "Немає комірки «Позначка» у сітці значків")
        XCTAssertTrue(checkCell.isSelected, "За замовчуванням не обрано значок «Позначка»")

        let more = app.buttons[AccessibilityID.iconOptionMore]
        XCTAssertTrue(more.waitForExistence(timeout: uiTimeout), "Немає восьмої комірки «…»")
        XCTAssertFalse(more.isSelected, "«…» обрано, хоча вибрано «Позначка»")
        XCTAssertEqual(more.label, "Усі значки", "Мітка VoiceOver комірки «…»")
    }

    /// Екран додавання: «…» → «Усі значки» → «Прання» → екран закрився, «Прання» у восьмій комірці замість «…»
    /// й обраний → «Додати» → на екрані перемикача обрано «Прання».
    @MainActor
    func testAddScreenIconFromAllIconsReplacesMoreAndIsSaved() throws {
        let app = XCUIApplication.launchedForTesting()
        let name = "Прання"
        let field = openAddScreen(in: app)

        pick(basket, from: app.buttons[AccessibilityID.iconOptionMore], what: "«…»", in: app)
        expectEighthCell(showing: basket, in: app)
        XCTAssertFalse(app.buttons[AccessibilityID.iconOption(check)].isSelected, "«Позначка» лишився обраним після вибору «Прання»")

        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: uiTimeout), "Натискання на поле не відкрило клавіатуру")
        field.typeText(name)
        let save = app.buttons[AccessibilityID.addSwitchSaveButton]
        XCTAssertTrue(save.waitForExistence(timeout: uiTimeout), "Немає кнопки «Додати»")
        save.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: uiTimeout), "«Додати» не закрило екран додавання")

        app.openSwitch(named: name)
        expectEighthCell(showing: basket, in: app, where: "на екрані перемикача")
    }

    /// Екран додавання: обрали «Прання» з «Усіх значків» → натиснули восьму комірку з «Прання» → знову «Усі значки»,
    /// у них виділено «Прання» → обрали основний «Замок» → у восьмій комірці знову «…», обрано «Замок».
    @MainActor
    func testAddScreenFeaturedIconFromAllIconsBringsBackMore() throws {
        let app = XCUIApplication.launchedForTesting()
        openAddScreen(in: app)

        pick(basket, from: app.buttons[AccessibilityID.iconOptionMore], what: "«…»", in: app)
        expectEighthCell(showing: basket, in: app)

        pick(lock, from: app.buttons[AccessibilityID.iconOption(basket)], what: "восьма комірка з «Прання»", in: app, currentSelection: basket)
        expectMoreCell(withFeaturedSelected: lock, in: app)
    }

    /// Екран перемикача: «…» → «Прання» → «Прання» у восьмій комірці й обраний; після повернення до списку
    /// й повторного відкриття — так само (значок збережено).
    @MainActor
    func testSwitchScreenIconFromAllIconsReplacesMore() throws {
        let app = XCUIApplication.launchedForTesting()
        let name = "Прання"
        app.addSwitch(named: name)
        app.openSwitch(named: name)

        XCTAssertTrue(waitForSelected(app.buttons[AccessibilityID.iconOption(check)]), "На екрані нового перемикача не обрано «Позначка»")
        pick(basket, from: app.buttons[AccessibilityID.iconOptionMore], what: "«…»", in: app, currentSelection: nil)
        expectEighthCell(showing: basket, in: app, where: "на екрані перемикача")

        app.goBackToList()
        app.openSwitch(named: name)
        expectEighthCell(showing: basket, in: app, where: "після повторного відкриття екрана перемикача")
    }

    /// Екран перемикача: обрали «Прання» з «Усіх значків» → восьма комірка з «Прання» → «Усі значки» з виділеним «Прання» →
    /// основний «Замок» → у восьмій комірці «…», обрано «Замок»; після повторного відкриття — так само.
    @MainActor
    func testSwitchScreenFeaturedIconFromAllIconsBringsBackMore() throws {
        let app = XCUIApplication.launchedForTesting()
        let name = "Двері зачинені"
        app.addSwitch(named: name)
        app.openSwitch(named: name)

        pick(basket, from: app.buttons[AccessibilityID.iconOptionMore], what: "«…»", in: app, currentSelection: nil)
        expectEighthCell(showing: basket, in: app, where: "на екрані перемикача")

        pick(lock, from: app.buttons[AccessibilityID.iconOption(basket)], what: "восьма комірка з «Прання»", in: app, currentSelection: basket)
        expectMoreCell(withFeaturedSelected: lock, in: app, where: "на екрані перемикача")

        app.goBackToList()
        app.openSwitch(named: name)
        expectMoreCell(withFeaturedSelected: lock, in: app, where: "після повторного відкриття екрана перемикача")
    }

    // MARK: - Допоміжне

    /// Натискає «+» у списку і чекає, поки екран додавання покажеться повністю.
    @MainActor
    @discardableResult
    private func openAddScreen(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        XCTAssertTrue(app.addSwitchButton.waitForExistence(timeout: uiTimeout), "Немає кнопки додавання в списку", file: file, line: line)
        app.addSwitchButton.tapAfterSystemBanner(file: file, line: line)
        let field = app.addSwitchNameField
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Немає поля назви на екрані додавання", file: file, line: line)
        XCTAssertTrue(
            waitUntilHittable(app.buttons[AccessibilityID.addSwitchSaveButton]),
            "Екран додавання не показано повністю", file: file, line: line
        )
        return field
    }

    /// Натискає `opener` (восьму комірку), перевіряє, що відкрилися «Усі значки» й у них виділено
    /// `currentSelection` (якщо задано), обирає `symbol` і перевіряє, що екран закрився.
    @MainActor
    private func pick(
        _ symbol: String, from opener: XCUIElement, what: String, in app: XCUIApplication,
        currentSelection: String? = nil, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(opener.waitForExistence(timeout: uiTimeout), "Немає комірки: \(what)", file: file, line: line)
        opener.tap()

        let option = app.buttons[AccessibilityID.allIconsOption(symbol)]
        XCTAssertTrue(option.waitForExistence(timeout: uiTimeout), "\(what) не відкрило «Усі значки» (немає \(symbol))", file: file, line: line)
        if let currentSelection {
            XCTAssertTrue(
                waitForSelected(app.buttons[AccessibilityID.allIconsOption(currentSelection)]),
                "В «Усіх значках» не виділено поточний значок \(currentSelection)", file: file, line: line
            )
        }
        XCTAssertFalse(option.isSelected, "\(symbol) уже виділено в «Усіх значках» — тест не перевірить вибір", file: file, line: line)
        option.tap()
        XCTAssertTrue(option.waitForNonExistence(timeout: uiTimeout), "Вибір \(symbol) не закрив «Усі значки»", file: file, line: line)
    }

    /// Восьма комірка показує `symbol` (не з основних) і обрана; «…» немає.
    @MainActor
    private func expectEighthCell(showing symbol: String, in app: XCUIApplication, where place: String = "", file: StaticString = #filePath, line: UInt = #line) {
        let cell = app.buttons[AccessibilityID.iconOption(symbol)]
        XCTAssertTrue(cell.waitForExistence(timeout: uiTimeout), "У сітці немає комірки з \(symbol) \(place)", file: file, line: line)
        XCTAssertTrue(waitForSelected(cell), "Комірку з \(symbol) не обрано \(place)", file: file, line: line)
        XCTAssertFalse(app.buttons[AccessibilityID.iconOptionMore].exists, "Замість \(symbol) у восьмій комірці лишилося «…» \(place)", file: file, line: line)
    }

    /// Обрано основний `symbol`, у восьмій комірці — «…» (не обрана), значка «Прання» у сітці немає.
    @MainActor
    private func expectMoreCell(withFeaturedSelected symbol: String, in app: XCUIApplication, where place: String = "", file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(waitForSelected(app.buttons[AccessibilityID.iconOption(symbol)]), "Не обрано \(symbol) \(place)", file: file, line: line)
        let more = app.buttons[AccessibilityID.iconOptionMore]
        XCTAssertTrue(more.waitForExistence(timeout: uiTimeout), "У восьмій комірці не повернулося «…» \(place)", file: file, line: line)
        XCTAssertFalse(more.isSelected, "«…» обрано, хоча вибрано основний \(symbol) \(place)", file: file, line: line)
        XCTAssertFalse(app.buttons[AccessibilityID.iconOption(basket)].exists, "\(basket) лишився в сітці \(place)", file: file, line: line)
    }
}
