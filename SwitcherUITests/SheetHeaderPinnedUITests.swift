import XCTest

/// Закріплена шапка аркушів (рішення 2026-12-16, вада з iPhone 15 Pro): у вікні правила й у вікні «Новий перемикач»
/// рядок «Скасувати» / «Зберегти» («Додати») стоїть на місці, а під ним прокручується лише вміст. Раніше шапка була
/// всередині прокрутки: з відкритою клавіатурою в полі «Через» аркуш прокручував вміст до поля, і «Скасувати» зникала за
/// верхнім краєм — натиснути її було неможливо.
///
/// Вимога в кожному тесті одна (`expectSheetHeaderPinned`): кнопки шапки там само, де одразу після відкриття вікна,
/// повністю нижче за рядок стану й вище за клавіатуру, і їх можна натиснути; з клавіатурою «Скасувати» натискається
/// просто — без прокрутки й без ховання клавіатури. Як шапка виглядає (тінь, тло під нею) — для tester.
///
/// Проганяти на «iPhone 17e» з екранною клавіатурою, тести з найбільшим шрифтом — ще й на «iPhone SE narrow».
final class SheetHeaderPinnedUITests: XCTestCase {
    private let switchName = "Газ горить"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Вікно правила

    /// Нове правило → «Через»: стерли й набрали 45, клавіатура відкрита й зупинилася → шапка на місці → «Скасувати»
    /// просто натискається (клавіатура ще відкрита) → панель «Нове нагадування не збережеться.».
    @MainActor
    func testRuleEditorHeaderStaysWithKeyboardInAmountField() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        try expectRuleHeaderPinnedWithKeyboard(in: app, size: "звичайний шрифт")
    }

    /// Те саме на найбільшому шрифті (accessibility XXXL): кнопки шапки можуть стояти одна під одною.
    @MainActor
    func testRuleEditorHeaderStaysWithKeyboardAtLargestFont() throws {
        let app = launchInLightTheme(arguments: largestFontLaunchArguments)
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        try expectRuleHeaderPinnedWithKeyboard(in: app, size: "accessibility XXXL")
    }

    /// Наявне правило → вікно прокручене до самого низу, до «Видалити нагадування» → шапка на тому самому місці, що й
    /// одразу після відкриття, кнопки можна натиснути.
    @MainActor
    func testRuleEditorHeaderStaysWhenScrolledToBottom() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        app.addReminderFromSwitchScreen()
        app.openReminderRow()
        let resting = app.sheetHeaderFrames(cancelID: AccessibilityID.reminderEditorCancelButton,
                                            confirmID: AccessibilityID.reminderEditorSaveButton)
        let summary = app.anyElement(AccessibilityID.reminderSummary)
        let summaryTop = summary.frame.minY

        let delete = app.buttons[AccessibilityID.reminderDeleteButton]
        XCTAssertTrue(delete.waitForExistence(timeout: uiTimeout), "Немає «Видалити нагадування»")
        revealToBottom(delete, in: app)
        XCTAssertLessThan(summary.frame.minY, summaryTop - 20,
                          "Вміст вікна правила не прокрутився (речення на \(summary.frame.minY), було \(summaryTop)) — тест нічого не перевірить")

        expectSheetHeaderPinned(resting, cancelID: AccessibilityID.reminderEditorCancelButton,
                                confirmID: AccessibilityID.reminderEditorSaveButton,
                                what: "Вікно правила прокручене до «Видалити нагадування»", in: app)
    }

    // MARK: - «Новий перемикач»

    /// «Новий перемикач» → «Примітка»: набрали довгу примітку на 18 рядків (курсор опускається під верх клавіатури, вміст
    /// прокручується за ним), клавіатура відкрита й зупинилася → шапка на місці → «Скасувати» просто натискається →
    /// панель «Перемикач не збережеться.».
    @MainActor
    func testAddSwitchHeaderStaysWithKeyboardInNote() throws {
        let app = XCUIApplication.launchedForTesting()
        try expectAddSwitchHeaderPinnedWithKeyboard(in: app, size: "звичайний шрифт")
    }

    /// Те саме на найбільшому шрифті (accessibility XXXL).
    @MainActor
    func testAddSwitchHeaderStaysWithKeyboardAtLargestFont() throws {
        let app = launchInLightTheme(arguments: largestFontLaunchArguments)
        try expectAddSwitchHeaderPinnedWithKeyboard(in: app, size: "accessibility XXXL")
    }

    /// «Новий перемикач» прокручений донизу — до розділу «Нагадування» і нижче → «Скасувати» і «Додати» на місці.
    @MainActor
    func testAddSwitchHeaderStaysWhenScrolledToReminders() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        let resting = app.sheetHeaderFrames(cancelID: AccessibilityID.addSwitchCancelButton,
                                            confirmID: AccessibilityID.addSwitchSaveButton)
        let name = app.addSwitchNameField
        let nameTop = name.frame.minY

        let preview = app.anyElement(AccessibilityID.addSwitchPreview)
        XCTAssertTrue(preview.waitForExistence(timeout: uiTimeout), "Немає розділу «Вигляд у списку»")
        revealToBottom(preview, in: app)
        XCTAssertTrue(app.buttons[AccessibilityID.addReminderButton].exists, "Немає «Додати нагадування»")
        XCTAssertLessThan(name.frame.minY, nameTop - 20,
                          "Вміст «Новий перемикач» не прокрутився (поле «Назва» на \(name.frame.minY), було \(nameTop)) — тест нічого не перевірить")

        expectSheetHeaderPinned(resting, cancelID: AccessibilityID.addSwitchCancelButton,
                                confirmID: AccessibilityID.addSwitchSaveButton,
                                what: "«Новий перемикач» прокручений до нагадувань", in: app)
    }

    // MARK: - Сценарії

    @MainActor
    private func expectRuleHeaderPinnedWithKeyboard(in app: XCUIApplication, size: String,
                                                    file: StaticString = #filePath, line: UInt = #line) throws {
        app.openNewReminderFromSwitchScreen(file: file, line: line)
        let cancelID = AccessibilityID.reminderEditorCancelButton
        let saveID = AccessibilityID.reminderEditorSaveButton
        let resting = app.sheetHeaderFrames(cancelID: cancelID, confirmID: saveID)

        let amount = app.textFields[AccessibilityID.reminderAmountField]
        XCTAssertTrue(amount.waitForExistence(timeout: uiTimeout), "Немає поля «Через»", file: file, line: line)
        app.revealInReminderSheet(amount, file: file, line: line)
        // Біля правого краю: курсор стає в кінець тексту, тож `clearText()` стирає все.
        amount.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: uiTimeout), "Поле «Через» не відкрило клавіатуру", file: file, line: line)
        amount.clearText()
        amount.typeText("45")
        XCTAssertTrue(waitForValue("45", of: amount), "У полі «Через» «\(amount.value ?? "nil")» замість 45", file: file, line: line)
        let cancel = app.buttons[cancelID]
        XCTAssertTrue(waitForKeyboardSettled(before: cancel, in: app),
                      "\(size): клавіатура не виїхала чи шапка не зупинилася", file: file, line: line)

        expectSheetHeaderPinned(resting, cancelID: cancelID, confirmID: saveID,
                                what: "\(size), клавіатура в полі «Через»", in: app, file: file, line: line)
        XCTAssertTrue(keyboard.exists, "\(size): клавіатура сховалася ще до «Скасувати»", file: file, line: line)
        cancel.tap()
        expectDiscardPanel(.reminder, message: DiscardPanelText.newRule, in: app, file: file, line: line)
    }

    @MainActor
    private func expectAddSwitchHeaderPinnedWithKeyboard(in app: XCUIApplication, size: String,
                                                         file: StaticString = #filePath, line: UInt = #line) throws {
        app.openAddSwitchScreen(file: file, line: line)
        let cancelID = AccessibilityID.addSwitchCancelButton
        let saveID = AccessibilityID.addSwitchSaveButton
        let resting = app.sheetHeaderFrames(cancelID: cancelID, confirmID: saveID)

        let note = app.addSwitchNoteField
        app.revealInAddSwitchSheet(note, file: file, line: line)
        note.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: uiTimeout), "Поле «Примітка» не відкрило клавіатуру", file: file, line: line)
        // Довга примітка: курсор опускається під верх клавіатури, і аркуш прокручує вміст за ним (Return у примітці —
        // перенос рядка).
        note.typeText("Перевірити" + String(repeating: "\nр", count: 17))
        XCTAssertTrue(waitForCondition { ((note.value as? String) ?? "").hasPrefix("Перевірити\nр") },
                      "У «Примітці» «\(note.value as? String ?? "nil")»", file: file, line: line)
        let cancel = app.buttons[cancelID]
        XCTAssertTrue(waitForKeyboardSettled(before: cancel, in: app),
                      "\(size): клавіатура не виїхала чи шапка не зупинилася", file: file, line: line)

        expectSheetHeaderPinned(resting, cancelID: cancelID, confirmID: saveID,
                                what: "\(size), клавіатура в полі «Примітка»", in: app, file: file, line: line)
        XCTAssertTrue(keyboard.exists, "\(size): клавіатура сховалася ще до «Скасувати»", file: file, line: line)
        cancel.tap()
        expectDiscardPanel(.addSwitch, message: DiscardPanelText.switchOnly, in: app, file: file, line: line)
    }

    /// Гортає вміст аркуша вгору (палець знизу вгору по лівому полю), доки `element` не стане цілком видно над низом
    /// екрана (40 pt смужки «додому»). Жест угору аркуша не закриває.
    @MainActor
    private func revealToBottom(_ element: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let window = app.windows.element(boundBy: 0)
        let frame = window.frame
        let lower = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.minX + 8, dy: frame.height * 0.7))
        let upper = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.minX + 8, dy: frame.height * 0.3))
        for _ in 0..<10 where !(element.isHittable && element.frame.maxY <= frame.maxY - 40) {
            lower.press(forDuration: 0.05, thenDragTo: upper, withVelocity: .default, thenHoldForDuration: 0.05)
        }
        settle(element, file: file, line: line)
        XCTAssertTrue(element.isHittable, "«\(element.label)» не видно навіть після прокрутки", file: file, line: line)
    }
}
