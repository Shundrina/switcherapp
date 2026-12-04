import XCTest

/// Картинка-перемикач у порожньому стані списку (поки немає жодного перемикача) — справжній перемикач:
/// натискання перемикає його, стан зберігається між запусками (UserDefaults, не SwiftData), за замовчуванням
/// увімкнено. Нічого не додає, в історію не пише, вікно «Додати перемикач» не відкриває.
///
/// Сховище SwiftData в тестовому режимі в пам'яті, а UserDefaults — ні, тож кожен тест починає з
/// `-UITestingResetEmptyStateToggle` (стан як на першому запуску). Повторні запуски для перевірки
/// збереження — без цього аргументу.
final class EmptyStateToggleUITests: XCTestCase {
    /// Скільки чекати, щоб переконатися, що вікно додавання НЕ відкрилося (анімація аркуша коротша).
    private let quietPeriod: TimeInterval = 2

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Перший запуск: картинка — перемикач для VoiceOver (не прихована), з українською міткою, увімкнена.
    /// Після вимкнення й запуску зі скиданням знову увімкнена — значення за замовчуванням «увімкнено».
    @MainActor
    func testEmptyStateToggleIsOnByDefault() throws {
        let app = launchWithResetState()
        let toggle = emptyStateToggle(in: app)

        XCTAssertTrue(waitForValue("1", of: toggle), "На першому запуску перемикач не увімкнений (value = \(String(describing: toggle.value)))")
        XCTAssertEqual(toggle.label, "Приклад перемикача", "Мітка перемикача для VoiceOver не та")

        toggle.tap()
        XCTAssertTrue(waitForValue("0", of: toggle), "Перемикач не вимкнувся після натискання")

        app.terminate()
        app.launch()

        let relaunched = emptyStateToggle(in: app)
        XCTAssertTrue(waitForValue("1", of: relaunched), "Після скидання стану перемикач не увімкнений, як на першому запуску")
    }

    /// Натискання перемикає картинку: увімкнено → вимкнено → увімкнено.
    @MainActor
    func testTapTogglesEmptyStateToggleBothWays() throws {
        let app = launchWithResetState()
        let toggle = emptyStateToggle(in: app)
        XCTAssertTrue(waitForValue("1", of: toggle), "Перемикач не увімкнений на старті")

        toggle.tap()
        XCTAssertTrue(waitForValue("0", of: toggle), "Перемикач не вимкнувся після першого натискання")

        toggle.tap()
        XCTAssertTrue(waitForValue("1", of: toggle), "Перемикач не увімкнувся знову після другого натискання")
    }

    /// Натискання на картинку не відкриває вікно «Додати перемикач» і не створює перемикача:
    /// список лишається порожнім, порожній стан з картинкою — на місці.
    @MainActor
    func testTapDoesNotOpenAddSheetOrCreateSwitch() throws {
        let app = launchWithResetState()
        let toggle = emptyStateToggle(in: app)

        toggle.tap()
        XCTAssertTrue(waitForValue("0", of: toggle), "Перемикач не вимкнувся після натискання")
        XCTAssertTrue(
            stays(app.addSwitchNameField, withoutBecoming: "exists == true", for: quietPeriod),
            "Натискання на картинку відкрило вікно «Додати перемикач»"
        )

        toggle.tap()
        XCTAssertTrue(waitForValue("1", of: toggle), "Перемикач не увімкнувся після другого натискання")
        XCTAssertTrue(
            stays(app.addSwitchNameField, withoutBecoming: "exists == true", for: quietPeriod),
            "Друге натискання на картинку відкрило вікно «Додати перемикач»"
        )

        XCTAssertEqual(app.cells.count, 0, "Після натискань на картинку в списку з'явився перемикач")
        XCTAssertTrue(toggle.exists, "Порожній стан зник після натискань на картинку")
    }

    /// Стан зберігається після закриття застосунку: вимкнений лишається вимкненим після повторного запуску,
    /// а знову увімкнений — увімкненим. Повторні запуски — без скидання стану.
    @MainActor
    func testEmptyStateToggleStatePersistsAcrossRelaunch() throws {
        let app = launchWithResetState()
        let toggle = emptyStateToggle(in: app)
        XCTAssertTrue(waitForValue("1", of: toggle), "Перемикач не увімкнений на старті")

        toggle.tap()
        XCTAssertTrue(waitForValue("0", of: toggle), "Перемикач не вимкнувся після натискання")

        relaunchKeepingState(app)
        let afterFirstRelaunch = emptyStateToggle(in: app)
        XCTAssertTrue(waitForValue("0", of: afterFirstRelaunch), "Вимкнений стан не зберігся після перезапуску (value = \(String(describing: afterFirstRelaunch.value)))")

        afterFirstRelaunch.tap()
        XCTAssertTrue(waitForValue("1", of: afterFirstRelaunch), "Перемикач не увімкнувся після натискання")

        relaunchKeepingState(app)
        let afterSecondRelaunch = emptyStateToggle(in: app)
        XCTAssertTrue(waitForValue("1", of: afterSecondRelaunch), "Увімкнений стан не зберігся після перезапуску (value = \(String(describing: afterSecondRelaunch.value)))")
    }

    /// Після додавання першого перемикача картинка зникає разом з порожнім станом.
    @MainActor
    func testEmptyStateToggleDisappearsAfterAddingSwitch() throws {
        let app = launchWithResetState()
        let toggle = emptyStateToggle(in: app)

        app.addSwitch(named: "Полила квіти")

        XCTAssertTrue(toggle.waitForNonExistence(timeout: uiTimeout), "Картинка-перемикач лишилася після додавання перемикача")
    }

    /// Видалили останній перемикач — картинка з'являється знову в збереженому стані (тут — вимкненою).
    @MainActor
    func testEmptyStateToggleReappearsInSavedStateAfterDeletingLastSwitch() throws {
        let app = launchWithResetState()
        let toggle = emptyStateToggle(in: app)
        toggle.tap()
        XCTAssertTrue(waitForValue("0", of: toggle), "Перемикач не вимкнувся після натискання")

        let row = app.addSwitch(named: "Двері зачинені")
        XCTAssertTrue(toggle.waitForNonExistence(timeout: uiTimeout), "Картинка-перемикач лишилася після додавання перемикача")

        row.revealTrailingSwipeActions()
        let deleteAction = app.buttons["Видалити"]
        XCTAssertTrue(deleteAction.waitForExistence(timeout: uiTimeout), "Після свайпу немає кнопки «Видалити»")
        deleteAction.tap()
        let alert = app.alerts["Видалити «Двері зачинені»?"]
        XCTAssertTrue(alert.waitForExistence(timeout: uiTimeout), "Немає вікна підтвердження видалення")
        alert.buttons["Видалити"].tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: uiTimeout), "Рядок лишився після видалення")

        let reappeared = emptyStateToggle(in: app)
        XCTAssertTrue(waitForValue("0", of: reappeared), "Після видалення останнього перемикача картинка не вимкнена, як була збережена (value = \(String(describing: reappeared.value)))")
    }

    // MARK: - Допоміжне

    /// Тестовий режим зі скинутим станом картинки — як на першому запуску.
    @MainActor
    private func launchWithResetState() -> XCUIApplication {
        XCUIApplication.launchedForTesting(arguments: [LaunchArgument.resetEmptyStateToggle])
    }

    /// Закриває й знову запускає застосунок без скидання стану картинки (тестовий режим лишається).
    @MainActor
    private func relaunchKeepingState(_ app: XCUIApplication) {
        app.terminate()
        app.launchArguments.removeAll { $0 == LaunchArgument.resetEmptyStateToggle }
        XCTAssertTrue(app.launchArguments.contains(LaunchArgument.uiTesting))
        app.launch()
    }

    /// Картинка-перемикач порожнього стану; тест падає, якщо її немає (або вона не перемикач для доступності).
    @MainActor
    private func emptyStateToggle(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let toggle = app.switches[AccessibilityID.emptyStateToggle]
        XCTAssertTrue(
            toggle.waitForExistence(timeout: uiTimeout),
            "Немає перемикача «\(AccessibilityID.emptyStateToggle)» у порожньому стані",
            file: file, line: line
        )
        return toggle
    }
}
