import XCTest

/// Видалення перемикача з його екрана: червона кнопка «Видалити перемикач» унизу, після історії →
/// те саме підтвердження, що й при свайпі в списку → «Видалити» повертає до списку без перемикача,
/// «Скасувати» лишає на екрані. Видалення нагадувань разом з перемикачем — у `ReminderUITests`.
final class SwitchScreenDeletionUITests: XCTestCase {
    /// Скільки чекати, щоб переконатися, що чогось НЕ сталося (екран не закрився, рядок не зник).
    private let quietPeriod: TimeInterval = 3

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Перемикач з історією → його екран → прокрутити донизу: є кнопка «Видалити перемикач»
    /// (така мітка для VoiceOver), і вона нижче за останній запис історії.
    @MainActor
    func testDeleteButtonIsAtBottomBelowHistory() throws {
        let app = XCUIApplication.launchedForTesting()
        let row = app.addSwitch(named: "Полила квіти")
        let rowToggle = row.switches[AccessibilityID.switchRowToggle]
        XCTAssertTrue(rowToggle.waitForExistence(timeout: uiTimeout), "Немає перемикача в рядку")
        rowToggle.tap()
        XCTAssertTrue(waitForValue("1", of: rowToggle), "Перемикач у рядку не увімкнувся — історія лишиться порожньою")

        app.openSwitch(named: "Полила квіти")
        let lastEvent = app.descendants(matching: .any).matching(identifier: AccessibilityID.historyEvent).firstMatch
        XCTAssertTrue(lastEvent.waitForExistence(timeout: uiTimeout), "В історії немає запису")

        let delete = revealDeleteButton(in: app)
        XCTAssertEqual(delete.label, "Видалити перемикач", "Мітка кнопки для VoiceOver не та")
        XCTAssertGreaterThanOrEqual(
            delete.frame.minY, lastEvent.frame.maxY - layoutTolerance,
            "Кнопка «Видалити перемикач» не під історією: кнопка y = \(delete.frame.minY), запис історії до y = \(lastEvent.frame.maxY)"
        )
    }

    /// «Видалити перемикач» → підтвердження, як при свайпі (заголовок «Видалити «назва»?», той самий текст,
    /// «Видалити» і «Скасувати») → «Скасувати»: вікно зникло, лишаємося на екрані перемикача; у списку він є.
    @MainActor
    func testCancelKeepsSwitchAndStaysOnItsScreen() throws {
        let app = XCUIApplication.launchedForTesting()
        app.addSwitch(named: "Двері зачинені")
        app.openSwitch(named: "Двері зачинені")

        let alert = showDeletionConfirmation(named: "Двері зачинені", in: app)
        XCTAssertTrue(
            alert.staticTexts["Історію перемикань теж буде видалено. Цю дію не можна скасувати."].exists,
            "У вікні підтвердження не той текст, що при свайпі"
        )
        XCTAssertTrue(alert.buttons["Скасувати"].exists, "У вікні підтвердження немає «Скасувати»")
        alert.buttons["Скасувати"].tap()

        XCTAssertTrue(alert.waitForNonExistence(timeout: uiTimeout), "Вікно підтвердження не зникло")
        let nameButton = app.buttons[AccessibilityID.switchNameButton]
        XCTAssertTrue(
            stays(nameButton, withoutBecoming: "exists == false", for: quietPeriod),
            "Після «Скасувати» екран перемикача закрився"
        )
        XCTAssertEqual(nameButton.label, "Двері зачинені", "Після «Скасувати» на екрані не той перемикач")
        XCTAssertTrue(app.buttons[AccessibilityID.deleteSwitchButton].exists, "Після «Скасувати» зникла кнопка «Видалити перемикач»")

        app.goBackToList()
        XCTAssertTrue(app.row(named: "Двері зачинені").waitForExistence(timeout: uiTimeout), "Перемикач зник зі списку після «Скасувати»")
    }

    /// Два перемикачі → екран одного → «Видалити перемикач» → «Видалити»: повернулися до списку,
    /// цього перемикача немає, інший на місці.
    @MainActor
    func testConfirmReturnsToListWithoutDeletedSwitch() throws {
        let app = XCUIApplication.launchedForTesting()
        app.addSwitch(named: "Полила квіти")
        app.addSwitch(named: "Газ горить")
        app.openSwitch(named: "Полила квіти")

        confirmDeletion(named: "Полила квіти", in: app)

        assertBackOnList(in: app)
        XCTAssertTrue(app.row(named: "Полила квіти").waitForNonExistence(timeout: uiTimeout), "Видалений перемикач лишився в списку")
        XCTAssertTrue(app.row(named: "Газ горить").exists, "Інший перемикач зник зі списку")
        XCTAssertEqual(app.cells.count, 1, "У списку має лишитися один перемикач")
    }

    /// Єдиний перемикач → його екран → «Видалити перемикач» → «Видалити»: список порожній, видно порожній стан.
    @MainActor
    func testDeletingLastSwitchShowsEmptyState() throws {
        let app = XCUIApplication.launchedForTesting()
        app.addSwitch(named: "Двері зачинені")
        app.openSwitch(named: "Двері зачинені")

        confirmDeletion(named: "Двері зачинені", in: app)

        assertBackOnList(in: app)
        XCTAssertTrue(
            app.switches[AccessibilityID.emptyStateToggle].waitForExistence(timeout: uiTimeout),
            "Після видалення останнього перемикача немає порожнього стану"
        )
        XCTAssertEqual(app.cells.count, 0, "Після видалення останнього перемикача список не порожній")
    }

    // MARK: - Допоміжне

    /// Прокручує екран перемикача донизу, доки кнопка «Видалити перемикач» не стане доступною для натискання.
    @MainActor
    private func revealDeleteButton(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let delete = app.buttons[AccessibilityID.deleteSwitchButton]
        XCTAssertTrue(
            delete.waitForExistence(timeout: uiTimeout),
            "На екрані перемикача немає кнопки «Видалити перемикач» (\(AccessibilityID.deleteSwitchButton))",
            file: file, line: line
        )
        for _ in 0..<6 where !delete.isHittable {
            app.scrollSwitchScreenUpAboveKeyboard(file: file, line: line)
        }
        XCTAssertTrue(delete.isHittable, "Кнопку «Видалити перемикач» не видно навіть після прокрутки", file: file, line: line)
        return delete
    }

    /// Натискає «Видалити перемикач» і повертає вікно підтвердження «Видалити «назва»?»; поки воно
    /// відкрите, екран перемикача на місці.
    @MainActor
    private func showDeletionConfirmation(named name: String, in app: XCUIApplication,
                                          file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        revealDeleteButton(in: app, file: file, line: line).tap()
        let alert = app.alerts["Видалити «\(name)»?"]
        XCTAssertTrue(alert.waitForExistence(timeout: uiTimeout), "Немає вікна «Видалити «\(name)»?»", file: file, line: line)
        XCTAssertTrue(alert.buttons["Видалити"].exists, "У вікні підтвердження немає «Видалити»", file: file, line: line)
        XCTAssertTrue(
            app.buttons[AccessibilityID.switchNameButton].exists,
            "Екран перемикача закрився ще до підтвердження", file: file, line: line
        )
        return alert
    }

    /// «Видалити перемикач» → «Видалити» у вікні підтвердження; вікно зникає.
    @MainActor
    private func confirmDeletion(named name: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let alert = showDeletionConfirmation(named: name, in: app, file: file, line: line)
        alert.buttons["Видалити"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: uiTimeout), "Вікно підтвердження не зникло", file: file, line: line)
    }

    /// Екран перемикача закрився, видно список (кнопка «+» доступна для натискання).
    @MainActor
    private func assertBackOnList(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(
            app.buttons[AccessibilityID.switchNameButton].waitForNonExistence(timeout: uiTimeout),
            "Після видалення екран перемикача не закрився", file: file, line: line
        )
        XCTAssertTrue(waitUntilHittable(app.addSwitchButton), "Після видалення не видно списку", file: file, line: line)
    }
}
