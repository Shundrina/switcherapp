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
        // Щойно відкрите вікно не прокручене: звідси `swipeDownAddSwitchSheet` знає, де верх вмісту.
        var previous = CGRect.null
        _ = waitUntil {
            let frame = self.addSwitchCancelButton.frame
            defer { previous = frame }
            return frame == previous
        }
        Self.addSwitchCancelRestingMinY = addSwitchCancelButton.frame.minY
    }

    /// Де «Скасувати» у щойно відкритому (не прокрученому) вікні «Новий перемикач» — запам'ятовує `openAddSwitchScreen`.
    @MainActor static var addSwitchCancelRestingMinY: CGFloat?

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
        // Повільний жест униз прокручує менше (без інерції), тож спроб більше.
        for _ in 0..<14 where !element.isHittable {
            let frame = window.frame
            let x = frame.minX + 8
            let upper = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: frame.height * 0.35))
            let lower = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: frame.height * 0.7))
            if element.frame.midY < frame.midY {
                // Палець униз — повільно й з паузою: швидкий жест униз на прокрученому до верху вікні — це змах, що
                // закриває вікно чи (зі змінами) показує панель «Не зберігати».
                upper.press(forDuration: 0.05, thenDragTo: lower, withVelocity: .slow, thenHoldForDuration: 0.3)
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

    /// Своя панель «Скасувати» (`ids.panel`).
    @MainActor
    func discardPanel(_ ids: DiscardPanelIDs) -> XCUIElement {
        anyElement(ids.panel)
    }

    /// Текст панелі — усередині неї.
    @MainActor
    func discardMessage(_ ids: DiscardPanelIDs) -> XCUIElement {
        discardPanel(ids).descendants(matching: .any).matching(identifier: ids.message).firstMatch
    }

    /// «Не зберігати» — усередині панелі.
    @MainActor
    func discardButton(_ ids: DiscardPanelIDs) -> XCUIElement {
        discardPanel(ids).buttons[ids.discard]
    }

    /// «Продовжити редагування» — усередині панелі.
    @MainActor
    func keepEditingButton(_ ids: DiscardPanelIDs) -> XCUIElement {
        discardPanel(ids).buttons[ids.keepEditing]
    }

    /// Панель «Скасувати» з чернетками вікна «Новий перемикач» (`addSwitchDiscardPanel`).
    @MainActor
    var addSwitchDiscardPanel: XCUIElement { discardPanel(.addSwitch) }

    @MainActor
    var addSwitchDiscardMessage: XCUIElement { discardMessage(.addSwitch) }

    @MainActor
    var addSwitchDiscardButton: XCUIElement { discardButton(.addSwitch) }

    @MainActor
    var addSwitchKeepEditingButton: XCUIElement { keepEditingButton(.addSwitch) }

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

    /// Змах униз по вікну «Новий перемикач», швидкий (`.fast`) і на 60 % висоти екрана — так закривають аркуш пальцем.
    /// Починається посередині рядка «Скасувати» / «Додати» (між кнопками), а не біля верху аркуша: змах за 6 pt від
    /// верху (y ≈ 53 на «iPhone 17e») iOS іноді сприймала як системний жест від верхнього краю — відкривався Центр
    /// сповіщень, застосунок ішов у фон (BACKLOG «Нестабільні екранні тести: змах аркуша відкриває Центр сповіщень»).
    /// Поки шапка була всередині прокрутки, звідти змах закривав аркуш, лише коли вміст не прокручений, тож спершу вікно
    /// прокручується до верху: «Скасувати» — там само, де одразу після `openAddSwitchScreen`. Із закріпленою шапкою
    /// (рішення 2026-12-15) «Скасувати» не рухається — прокрутка нічого не робить, а змах по шапці тягне сам аркуш. Прокрутка — повільна, з паузою, по лівому полю: така аркуш
    /// не закриває.
    @MainActor
    func swipeDownAddSwitchSheet(file: StaticString = #filePath, line: UInt = #line) {
        let window = windows.element(boundBy: 0)
        let cancel = addSwitchCancelButton
        XCTAssertTrue(cancel.waitForExistence(timeout: uiTimeout), "Немає «Скасувати» у вікні «Новий перемикач»", file: file, line: line)
        guard let restingMinY = Self.addSwitchCancelRestingMinY else {
            XCTFail("Вікно «Новий перемикач» відкрито не через openAddSwitchScreen — невідомо, де верх вмісту", file: file, line: line)
            return
        }
        let frame = window.frame
        let upper = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.minX + 8, dy: frame.height * 0.35))
        let lower = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.minX + 8, dy: frame.height * 0.7))
        for _ in 0..<14 where cancel.frame.minY < restingMinY - 1 {
            upper.press(forDuration: 0.05, thenDragTo: lower, withVelocity: .slow, thenHoldForDuration: 0.3)
            var previous = CGRect.null
            _ = waitUntil {
                let current = cancel.frame
                defer { previous = current }
                return current == previous
            }
        }
        XCTAssertEqual(cancel.frame.minY, restingMinY, accuracy: 1, "Вікно «Новий перемикач» не прокрутилося до верху перед змахом",
                       file: file, line: line)
        let start = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: cancel.frame.midY))
        let end = start.withOffset(CGVector(dx: 0, dy: frame.height * 0.6))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
    }
}

/// Ідентифікатори своєї панелі «Не зберігати» (`DiscardChangesPanel`): у вікні «Новий перемикач» і у вікні правила.
/// Панель та сама — текст, «Продовжити редагування» першою, «Не зберігати» червоним, — лише ідентифікатори свої,
/// щоб тест відрізняв панель правила від панелі «Новий перемикач» під нею.
struct DiscardPanelIDs {
    let panel: String
    let message: String
    let discard: String
    let keepEditing: String
    /// Елемент вікна, поверх якого панель (вікно не має закритися, поки панель відкрита), і назва вікна для повідомлень.
    let window: String
    let windowName: String

    static let addSwitch = DiscardPanelIDs(
        panel: AccessibilityID.addSwitchDiscardPanel, message: AccessibilityID.addSwitchDiscardMessage,
        discard: AccessibilityID.addSwitchDiscardButton, keepEditing: AccessibilityID.addSwitchKeepEditingButton,
        window: AccessibilityID.addSwitchNameField, windowName: "«Новий перемикач»"
    )
    static let reminder = DiscardPanelIDs(
        panel: AccessibilityID.reminderDiscardPanel, message: AccessibilityID.reminderDiscardMessage,
        discard: AccessibilityID.reminderDiscardButton, keepEditing: AccessibilityID.reminderKeepEditingButton,
        window: AccessibilityID.reminderEditorSaveButton, windowName: "правила"
    )
}

/// Кнопки панелі «Скасувати» стоять одна під одною: їхні рамки не перетинаються по висоті (у рядок — стоять поруч
/// на одній висоті).
func discardPanelButtonsAreStacked(_ a: CGRect, _ b: CGRect) -> Bool {
    a.maxY <= b.minY + layoutTolerance || b.maxY <= a.minY + layoutTolerance
}

extension XCTestCase {
    /// Панель «Скасувати» з чернетками: своя панель `addSwitchDiscardPanel` з текстом «Перемикач і <reminderWord>
    /// не збережуться.» (див. `expectDiscardPanel(_:message:in:)`).
    @MainActor
    func expectDiscardPanel(reminderWord: String, in app: XCUIApplication,
                            file: StaticString = #filePath, line: UInt = #line) {
        expectDiscardPanel(.addSwitch, message: "Перемикач і \(reminderWord) не збережуться.", in: app, file: file, line: line)
    }

    /// Своя панель «Не зберігати» `ids.panel` (після «Скасувати» чи змаху вниз) з текстом `message`, кнопками «Не зберігати»
    /// і «Продовжити редагування» (обидві всередині панелі, повністю на екрані й доступні для натискання); системного
    /// меню немає (ні аркуша дій, ні вікна, ні зайвої кнопки «Скасувати»); вікно під панеллю не закрилося — є елемент
    /// `window` або, якщо його не задано, `ids.window` (на екрані «Повтори» головного вікна правила з «Зберегти» в
    /// дереві немає, тож ознака там — сам екран «Повтори»). Першою йде головна «Продовжити редагування»: якщо кнопки стоять одна під одною — вона вище, якщо в
    /// рядок — ліворуч.
    @MainActor
    func expectDiscardPanel(_ ids: DiscardPanelIDs, message expectedMessage: String, in app: XCUIApplication,
                            window: XCUIElement? = nil, file: StaticString = #filePath, line: UInt = #line) {
        let panel = app.discardPanel(ids)
        XCTAssertTrue(panel.waitForExistence(timeout: uiTimeout),
                      "Поверх вікна \(ids.windowName) немає своєї панелі «\(ids.panel)»", file: file, line: line)
        settle(panel, file: file, line: line)

        let message = app.discardMessage(ids)
        XCTAssertTrue(message.waitForExistence(timeout: uiTimeout),
                      "У панелі немає тексту «\(ids.message)»", file: file, line: line)
        XCTAssertEqual(plainText(message.label), expectedMessage, file: file, line: line)

        let discard = app.discardButton(ids)
        let keep = app.keepEditingButton(ids)
        XCTAssertTrue(discard.exists, "У панелі немає «Не зберігати» (\(ids.discard))", file: file, line: line)
        XCTAssertTrue(keep.exists, "У панелі немає «Продовжити редагування» (\(ids.keepEditing))", file: file, line: line)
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
        XCTAssertTrue((window ?? app.anyElement(ids.window)).exists, "Вікно \(ids.windowName) закрилося, не дочекавшись відповіді в панелі",
                      file: file, line: line)
    }
}
