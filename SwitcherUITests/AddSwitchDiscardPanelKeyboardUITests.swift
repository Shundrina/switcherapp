import XCTest

/// «Скасувати» у вікні «Новий перемикач» з чернеткою, коли відкрита екранна клавіатура (знахідка reviewer 2026-12-12):
/// `cancel()` не знімав фокус з «Назви» чи «Примітки», і клавіатура могла лишитися над низькою панеллю «Скасувати» й
/// закрити її кнопки.
///
/// Вимога: після «Скасувати» обидві кнопки панелі — «Продовжити редагування» і «Не зберігати» — видно й можна
/// натиснути: або клавіатура сховалася, або кнопки цілком вище за її верх. Як саме цього досягти (зняти фокус чи
/// підняти панель), тест не вимагає.
///
/// Проганяти на «iPhone 17e» з екранною клавіатурою (див. CLAUDE.md): з апаратною клавіатурою Mac екранної немає, і
/// тест не почнеться (перевірка «клавіатура відкрилася»).
final class AddSwitchDiscardPanelKeyboardUITests: XCTestCase {
    private let typedName = "Газ"
    private let typedNote = "Перевірити"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Чернетка → торкнулися «Примітки», набрали текст, клавіатура відкрита → «Скасувати» (над клавіатурою) → панель:
    /// обидві кнопки видно й можна натиснути, клавіатура їх не закриває → «Продовжити редагування» справді спрацьовує.
    @MainActor
    func testCancelWithKeyboardOpenInNoteShowsPanelButtonsAboveKeyboard() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.addDraftReminderOnAddSwitchScreen()

        let note = app.addSwitchNoteField
        app.revealInAddSwitchSheet(note)
        note.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: uiTimeout), "Натискання на «Примітку» не відкрило клавіатуру")
        note.typeText(typedNote)
        XCTAssertTrue(waitForValue(typedNote, of: note), "У «Примітці» «\(note.value as? String ?? "nil")» замість «\(typedNote)»")

        expectCancelShowsPanelAboveKeyboard(in: app, field: "«Примітка»")
    }

    /// Чернетка → торкнулися «Назви», набрали текст, клавіатура відкрита → «Скасувати» (над клавіатурою) → панель:
    /// обидві кнопки видно й можна натиснути, клавіатура їх не закриває → «Продовжити редагування» справді спрацьовує.
    @MainActor
    func testCancelWithKeyboardOpenInNameShowsPanelButtonsAboveKeyboard() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.addDraftReminderOnAddSwitchScreen()

        let name = app.addSwitchNameField
        app.revealInAddSwitchSheet(name)
        name.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: uiTimeout), "Натискання на «Назву» не відкрило клавіатуру")
        name.typeText(typedName)
        XCTAssertTrue(waitForValue(typedName, of: name), "У «Назві» «\(name.value as? String ?? "nil")» замість «\(typedName)»")

        expectCancelShowsPanelAboveKeyboard(in: app, field: "«Назва»")
    }

    // MARK: - Перевірки

    /// Клавіатура відкрита → «Скасувати» видно над нею → натискання → панель «Скасувати» (`expectDiscardPanel`) →
    /// клавіатура сховалася або обидві кнопки панелі цілком вище за її верх, і обидві доступні для натискання →
    /// «Продовжити редагування» → панель зникла, вікно «Новий перемикач» з чернеткою на місці.
    @MainActor
    private func expectCancelShowsPanelAboveKeyboard(in app: XCUIApplication, field: String,
                                                     file: StaticString = #filePath, line: UInt = #line) {
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.exists, "\(field): клавіатура сховалася ще до «Скасувати» — тест нічого не перевірить",
                      file: file, line: line)
        let cancel = app.addSwitchCancelButton
        XCTAssertTrue(cancel.isHittable, "\(field): «Скасувати» не видно з відкритою клавіатурою", file: file, line: line)
        XCTAssertLessThanOrEqual(cancel.frame.maxY, keyboard.frame.minY,
                                 "\(field): «Скасувати» під клавіатурою (\(cancel.frame), клавіатура \(keyboard.frame))",
                                 file: file, line: line)
        cancel.tap()

        expectDiscardPanel(reminderWord: "1 нагадування", in: app, file: file, line: line)
        let discard = app.addSwitchDiscardButton
        let keep = app.addSwitchKeepEditingButton
        // Чекаємо, поки клавіатура сховається чи панель стане над нею (обидві анімації ще можуть тривати).
        func buttonsClearOfKeyboard() -> Bool {
            guard keyboard.exists else { return true }
            let top = keyboard.frame.minY
            return keep.frame.maxY <= top + layoutTolerance && discard.frame.maxY <= top + layoutTolerance
        }
        XCTAssertTrue(waitForCondition { buttonsClearOfKeyboard() },
                      "\(field): клавіатура закриває кнопки панелі — «Продовжити редагування» \(keep.frame), «Не зберігати» \(discard.frame), клавіатура \(keyboard.exists ? "\(keyboard.frame)" : "немає")",
                      file: file, line: line)
        attach(app.screenshot(), named: "Панель «Скасувати» після клавіатури в полі \(field)")
        XCTAssertTrue(waitUntilHittable(keep), "\(field): «Продовжити редагування» не можна натиснути", file: file, line: line)
        XCTAssertTrue(waitUntilHittable(discard), "\(field): «Не зберігати» не можна натиснути", file: file, line: line)

        keep.tap()
        XCTAssertTrue(app.addSwitchDiscardPanel.waitForNonExistence(timeout: uiTimeout),
                      "\(field): панель не зникла після «Продовжити редагування»", file: file, line: line)
        XCTAssertTrue(app.addSwitchSaveButton.exists, "\(field): «Продовжити редагування» закрило вікно «Новий перемикач»",
                      file: file, line: line)
        XCTAssertEqual(app.buttons.matching(identifier: AccessibilityID.reminderRow).count, 1,
                       "\(field): чернетка загубилася після «Продовжити редагування»", file: file, line: line)
    }
}
