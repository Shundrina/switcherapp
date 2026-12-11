import XCTest

/// Кроки для тестів «Сповіщення вимкнено» й підказки про кнопки сповіщення (гілка «Дозвіл і підказки»).
extension XCUIApplication {
    /// Картка «Сповіщення вимкнено» (на головному чи на екрані перемикача — що відкрито).
    @MainActor
    var notificationsDisabledCard: XCUIElement {
        anyElement(AccessibilityID.notificationsDisabledCard)
    }

    /// Разова картка-підказка про кнопки сповіщення на екрані перемикача.
    @MainActor
    var notificationActionsHintCard: XCUIElement {
        anyElement(AccessibilityID.notificationActionsHintCard)
    }

    /// Мітки рядків правил на екрані перемикача, зі звичайними пробілами, у порядку на екрані.
    @MainActor
    var reminderRowLabels: [String] {
        buttons.matching(identifier: AccessibilityID.reminderRow).allElementsBoundByIndex.map { plainText($0.label) }
    }

    /// Прокручує екран перемикача, доки елемент не стане доступним для натискання.
    @MainActor
    func showOnSwitchScreen(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: uiTimeout), "Немає елемента «\(element.identifier)»", file: file, line: line)
        for _ in 0..<6 where !element.isHittable {
            scrollSwitchScreenUpAboveKeyboard(file: file, line: line)
        }
        XCTAssertTrue(element.isHittable, "Елемент «\(element.label)» не видно навіть після прокрутки", file: file, line: line)
    }

    /// На екрані перемикача натискає «Додати нагадування» й чекає на вікно правила.
    @MainActor
    func openNewReminderFromSwitchScreen(file: StaticString = #filePath, line: UInt = #line) {
        let add = buttons[AccessibilityID.addReminderButton]
        showOnSwitchScreen(add, file: file, line: line)
        add.tap()
        XCTAssertTrue(buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
                      "Вікно правила не відкрилося", file: file, line: line)
    }

    /// Відкриває вікно наявного правила натисканням на його рядок (`index` — по порядку на екрані).
    @MainActor
    func openReminderRow(at index: Int = 0, file: StaticString = #filePath, line: UInt = #line) {
        let row = buttons.matching(identifier: AccessibilityID.reminderRow).element(boundBy: index)
        showOnSwitchScreen(row, file: file, line: line)
        row.tap()
        XCTAssertTrue(buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
                      "Натискання на рядок не відкрило вікно правила", file: file, line: line)
    }

    /// «Зберегти» у вікні правила; чекає, поки вікно закриється.
    @MainActor
    func saveOpenReminder(file: StaticString = #filePath, line: UInt = #line) {
        let save = buttons[AccessibilityID.reminderEditorSaveButton]
        XCTAssertTrue(save.waitForExistence(timeout: uiTimeout), "Немає «Зберегти» у вікні правила", file: file, line: line)
        if !save.isHittable {
            revealInReminderSheet(save, file: file, line: line)
        }
        XCTAssertTrue(save.isEnabled, "«Зберегти» недоступна", file: file, line: line)
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: uiTimeout), "Вікно правила не закрилося після «Зберегти»", file: file, line: line)
    }

    /// Обирає варіант «Коли» (`on` / `off` / `always`) у відкритому вікні правила.
    @MainActor
    func selectReminderCondition(_ condition: String, file: StaticString = #filePath, line: UInt = #line) {
        let option = buttons[AccessibilityID.reminderConditionOption(condition)]
        XCTAssertTrue(option.waitForExistence(timeout: uiTimeout), "Немає варіанта «Коли» \(condition)", file: file, line: line)
        option.tap()
        XCTAssertTrue(waitUntil { option.isSelected }, "Натискання не обрало «Коли» \(condition)", file: file, line: line)
    }

    /// На екрані перемикача додає правило: «Додати нагадування» → (умова `condition`, якщо задано) → «Зберегти» →
    /// чекає, поки рядків правил стане на один більше.
    @MainActor
    func addReminderFromSwitchScreen(condition: String? = nil, file: StaticString = #filePath, line: UInt = #line) {
        let before = buttons.matching(identifier: AccessibilityID.reminderRow).count
        openNewReminderFromSwitchScreen(file: file, line: line)
        if let condition {
            selectReminderCondition(condition, file: file, line: line)
        }
        saveOpenReminder(file: file, line: line)
        XCTAssertTrue(waitUntil { self.buttons.matching(identifier: AccessibilityID.reminderRow).count == before + 1 },
                      "Рядок нового правила не з'явився: \(reminderRowLabels)", file: file, line: line)
    }
}
