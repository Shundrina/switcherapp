import XCTest

/// Кроки для тестів розділу «Нагадування» у вікні «Новий перемикач» (етап 3, гілка 3).
extension XCUIApplication {
    @MainActor
    var addSwitchSaveButton: XCUIElement {
        buttons[AccessibilityID.addSwitchSaveButton]
    }

    @MainActor
    var addSwitchCancelButton: XCUIElement {
        buttons[AccessibilityID.addSwitchCancelButton]
    }

    /// Прокрутка вікна «Новий перемикач» — та, у якій поле «Назва» (поле є в дереві доступності, навіть
    /// прокручене за край).
    @MainActor
    var addSwitchScrollView: XCUIElement {
        windows.element(boundBy: 0).scrollViews
            .containing(.textField, identifier: AccessibilityID.addSwitchNameField).firstMatch
    }

    /// Верх видимої частини вікна «Новий перемикач» (з невеликим відступом від краю аркуша).
    @MainActor
    var addSwitchSheetTop: CGFloat {
        addSwitchScrollView.frame.minY + 8
    }

    /// Натискає «+» у списку й чекає, поки вікно «Новий перемикач» покажеться повністю. Нічого не змінює.
    @MainActor
    func openAddSwitchScreen(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(addSwitchButton.waitForExistence(timeout: uiTimeout), "Немає кнопки додавання в списку", file: file, line: line)
        addSwitchButton.tapAfterSystemBanner(file: file, line: line)
        XCTAssertTrue(addSwitchNameField.waitForExistence(timeout: uiTimeout), "Немає поля назви на екрані додавання", file: file, line: line)
        XCTAssertTrue(waitUntil { self.addSwitchSaveButton.exists && self.addSwitchSaveButton.isHittable },
                      "Екран додавання не показано повністю", file: file, line: line)
    }

    /// Вводить назву в поле «Назва» й ховає клавіатуру «Готово».
    @MainActor
    func typeAddSwitchName(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let field = addSwitchNameField
        revealInAddSwitchSheet(field, file: file, line: line)
        field.tap()
        XCTAssertTrue(keyboards.firstMatch.waitForExistence(timeout: uiTimeout), "Клавіатура не відкрилася", file: file, line: line)
        field.typeText(name)
        field.typeText("\n")
        XCTAssertTrue(keyboards.firstMatch.waitForNonExistence(timeout: uiTimeout), "Клавіатура не сховалася", file: file, line: line)
        XCTAssertTrue(waitUntil { (field.value as? String) == name },
                      "У полі «Назва» «\(field.value as? String ?? "nil")» замість «\(name)»", file: file, line: line)
    }

    /// Прокручує вікно «Новий перемикач», доки елемент не стане доступним для натискання. Жест — по лівому полю
    /// аркуша (8 pt від краю: поза полями, кольорами й значками, які починаються з 16 pt), між 35 % і 70 % висоти
    /// вікна. Не по правому: там смуга прокрутки, і на iPhone 17e з accessibility XXXL після першого жесту вона
    /// стояла якраз над точкою наступного (x = maxX − 6, 70 % висоти) — жест хапав смугу й тягнув її вгору, і вікно
    /// відскакувало на початок (запис екрана, 2026-12-12).
    @MainActor
    func revealInAddSwitchSheet(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: uiTimeout), "Немає елемента «\(element.identifier)» у вікні «Новий перемикач»",
                      file: file, line: line)
        let window = windows.element(boundBy: 0)
        for _ in 0..<8 where !element.isHittable {
            let frame = window.frame
            let x = frame.minX + 8
            let upper = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: frame.height * 0.35))
            let lower = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: frame.height * 0.7))
            if element.frame.midY < frame.midY {
                upper.press(forDuration: 0.05, thenDragTo: lower, withVelocity: .default, thenHoldForDuration: 0.05)
            } else {
                lower.press(forDuration: 0.05, thenDragTo: upper, withVelocity: .default, thenHoldForDuration: 0.05)
            }
        }
        XCTAssertTrue(element.isHittable, "Елемент «\(element.label)» не видно навіть після прокрутки вікна «Новий перемикач»",
                      file: file, line: line)
    }

    /// У вікні «Новий перемикач» натискає «Додати нагадування» й чекає на вікно правила.
    @MainActor
    func openNewReminderFromAddSwitchScreen(file: StaticString = #filePath, line: UInt = #line) {
        let add = buttons[AccessibilityID.addReminderButton]
        XCTAssertTrue(add.waitForExistence(timeout: uiTimeout), "У вікні «Новий перемикач» немає «Додати нагадування»", file: file, line: line)
        revealInAddSwitchSheet(add, file: file, line: line)
        add.tap()
        XCTAssertTrue(buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
                      "Вікно правила не відкрилося з вікна «Новий перемикач»", file: file, line: line)
    }

    /// У вікні «Новий перемикач» додає чернетку: «Додати нагадування» → (умова `condition`, якщо задано) →
    /// «Зберегти» → вікно правила закрилося, вікно «Новий перемикач» на місці, рядків стало на один більше.
    @MainActor
    func addDraftReminderOnAddSwitchScreen(condition: String? = nil, file: StaticString = #filePath, line: UInt = #line) {
        let before = buttons.matching(identifier: AccessibilityID.reminderRow).count
        openNewReminderFromAddSwitchScreen(file: file, line: line)
        if let condition {
            selectReminderCondition(condition, file: file, line: line)
        }
        saveOpenReminder(file: file, line: line)
        XCTAssertTrue(addSwitchSaveButton.exists, "Після «Зберегти» у вікні правила закрилося й вікно «Новий перемикач»",
                      file: file, line: line)
        XCTAssertTrue(waitUntil { self.buttons.matching(identifier: AccessibilityID.reminderRow).count == before + 1 },
                      "Рядок нової чернетки не з'явився у вікні «Новий перемикач»: \(reminderRowLabels)", file: file, line: line)
    }

    /// Натискає «Додати» у вікні «Новий перемикач» і чекає, поки вікно закриється.
    @MainActor
    func confirmAddSwitch(file: StaticString = #filePath, line: UInt = #line) {
        let save = addSwitchSaveButton
        revealInAddSwitchSheet(save, file: file, line: line)
        XCTAssertTrue(save.isEnabled, "«Додати» недоступна", file: file, line: line)
        save.tap()
        XCTAssertTrue(addSwitchNameField.waitForNonExistence(timeout: uiTimeout), "«Додати» не закрило вікно «Новий перемикач»",
                      file: file, line: line)
    }

    /// Натискає «Скасувати» у вікні «Новий перемикач».
    @MainActor
    func tapAddSwitchCancel(file: StaticString = #filePath, line: UInt = #line) {
        let cancel = addSwitchCancelButton
        revealInAddSwitchSheet(cancel, file: file, line: line)
        cancel.tap()
    }

    /// Будь-який елемент з міткою `text` — зі звичайними чи нерозривними пробілами.
    @MainActor
    func element(withPlainLabel text: String) -> XCUIElement {
        let nbspVariant = text.replacingOccurrences(of: " ", with: "\u{00A0}")
        return descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ OR label == %@", text, nbspVariant)).firstMatch
    }

    // MARK: Панель «Скасувати»

    /// Панель «Скасувати» з чернетками (`addSwitchDiscardPanel`).
    @MainActor
    var addSwitchDiscardPanel: XCUIElement {
        anyElement(AccessibilityID.addSwitchDiscardPanel)
    }

    /// Текст панелі — усередині неї.
    @MainActor
    var addSwitchDiscardMessage: XCUIElement {
        addSwitchDiscardPanel.descendants(matching: .any).matching(identifier: AccessibilityID.addSwitchDiscardMessage).firstMatch
    }

    /// «Не зберігати» — усередині панелі.
    @MainActor
    var addSwitchDiscardButton: XCUIElement {
        addSwitchDiscardPanel.buttons[AccessibilityID.addSwitchDiscardButton]
    }

    /// «Продовжити редагування» — усередині панелі.
    @MainActor
    var addSwitchKeepEditingButton: XCUIElement {
        addSwitchDiscardPanel.buttons[AccessibilityID.addSwitchKeepEditingButton]
    }

    /// Кнопки з написом «Скасувати», крім «Скасувати» в шапці вікна «Новий перемикач» (і крім кнопки «Скасувати»
    /// вікна правила): так виглядає зайва системна кнопка `confirmationDialog`.
    @MainActor
    var extraCancelButtons: XCUIElementQuery {
        buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@ AND identifier != %@", "Скасувати",
                                     AccessibilityID.addSwitchCancelButton, AccessibilityID.reminderEditorCancelButton))
    }

    /// Свайп униз по панелі «Скасувати»: від верху панелі (над текстом, поза кнопками), швидкий, на 40 % висоти
    /// екрана — так аркуш змахують пальцем.
    @MainActor
    func swipeDownDiscardPanel() {
        let window = windows.element(boundBy: 0)
        let panel = addSwitchDiscardPanel.frame
        let start = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: panel.midX, dy: panel.minY + 8))
        let end = start.withOffset(CGVector(dx: 0, dy: window.frame.height * 0.4))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// Свайп униз по верху аркуша «Новий перемикач» (по смужці-ручці), швидкий і на пів екрана — так закривають
    /// аркуш пальцем.
    @MainActor
    func swipeDownAddSwitchSheet() {
        let window = windows.element(boundBy: 0)
        let top = addSwitchScrollView.frame.minY
        let start = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: window.frame.midX, dy: top + 6))
        let end = start.withOffset(CGVector(dx: 0, dy: window.frame.height * 0.6))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
    }
}

/// Кнопки панелі «Скасувати» стоять одна під одною: їхні рамки не перетинаються по висоті (у рядок — стоять поруч
/// на одній висоті).
func discardPanelButtonsAreStacked(_ a: CGRect, _ b: CGRect) -> Bool {
    a.maxY <= b.minY + layoutTolerance || b.maxY <= a.minY + layoutTolerance
}

extension XCTestCase {
    /// Панель «Скасувати» з чернетками: своя панель `addSwitchDiscardPanel` з текстом «Перемикач і <reminderWord>
    /// не збережуться.», кнопками «Не зберігати» і «Продовжити редагування» (обидві всередині панелі, повністю на
    /// екрані й доступні для натискання); системного меню немає (ні аркуша дій, ні вікна, ні зайвої кнопки
    /// «Скасувати»); вікно «Новий перемикач» під панеллю не закрилося. Першою йде головна «Продовжити редагування»:
    /// якщо кнопки стоять одна під одною — вона вище, якщо в рядок — ліворуч.
    @MainActor
    func expectDiscardPanel(reminderWord: String, in app: XCUIApplication,
                            file: StaticString = #filePath, line: UInt = #line) {
        let panel = app.addSwitchDiscardPanel
        XCTAssertTrue(panel.waitForExistence(timeout: uiTimeout),
                      "«Скасувати» з чернеткою не показало свою панель «\(AccessibilityID.addSwitchDiscardPanel)»", file: file, line: line)
        settle(panel, file: file, line: line)

        let message = app.addSwitchDiscardMessage
        XCTAssertTrue(message.waitForExistence(timeout: uiTimeout),
                      "У панелі немає тексту «\(AccessibilityID.addSwitchDiscardMessage)»", file: file, line: line)
        XCTAssertEqual(plainText(message.label), "Перемикач і \(reminderWord) не збережуться.", file: file, line: line)

        let discard = app.addSwitchDiscardButton
        let keep = app.addSwitchKeepEditingButton
        XCTAssertTrue(discard.exists, "У панелі немає «Не зберігати» (\(AccessibilityID.addSwitchDiscardButton))", file: file, line: line)
        XCTAssertTrue(keep.exists, "У панелі немає «Продовжити редагування» (\(AccessibilityID.addSwitchKeepEditingButton))",
                      file: file, line: line)
        XCTAssertEqual(plainText(discard.label), "Не зберігати", file: file, line: line)
        XCTAssertEqual(plainText(keep.label), "Продовжити редагування", file: file, line: line)

        let screen = app.windows.element(boundBy: 0).frame
        for (element, name) in [(message, "Текст панелі"), (discard, "«Не зберігати»"), (keep, "«Продовжити редагування»")] {
            XCTAssertTrue(screen.contains(element.frame),
                          "\(name) не вміщається на екрані: \(element.frame), екран \(screen)", file: file, line: line)
        }
        XCTAssertTrue(waitUntilHittable(discard), "«Не зберігати» не можна натиснути", file: file, line: line)
        XCTAssertTrue(waitUntilHittable(keep), "«Продовжити редагування» не можна натиснути", file: file, line: line)

        // Головна «Продовжити редагування» — першою: у стовпці вище, у рядку ліворуч.
        let keepFrame = keep.frame
        let discardFrame = discard.frame
        if discardPanelButtonsAreStacked(keepFrame, discardFrame) {
            XCTAssertLessThanOrEqual(keepFrame.maxY, discardFrame.minY + layoutTolerance,
                                     "Кнопки стовпцем: першою (вище) має йти «Продовжити редагування» (\(keepFrame)), а не «Не зберігати» (\(discardFrame))",
                                     file: file, line: line)
        } else {
            XCTAssertLessThanOrEqual(keepFrame.maxX, discardFrame.minX + layoutTolerance,
                                     "Кнопки в рядок: ліворуч має бути «Продовжити редагування» (\(keepFrame)), а не «Не зберігати» (\(discardFrame))",
                                     file: file, line: line)
        }

        XCTAssertFalse(app.sheets.firstMatch.exists, "Показано системне меню (аркуш дій), а не свою панель", file: file, line: line)
        XCTAssertFalse(app.alerts.firstMatch.exists, "Показано системне вікно, а не свою панель", file: file, line: line)
        XCTAssertEqual(app.extraCancelButtons.count, 0,
                       "Зайва кнопка «Скасувати» (системне меню): \(app.extraCancelButtons.allElementsBoundByIndex.map(\.identifier))",
                       file: file, line: line)
        XCTAssertTrue(app.addSwitchNameField.exists, "Вікно «Новий перемикач» закрилося, не дочекавшись відповіді в панелі",
                      file: file, line: line)
    }
}
