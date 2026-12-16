import XCTest

/// Коли «Новий перемикач» перепитує (рішення 2026-12-14). Панель «Не зберігати» — і на «Скасувати», і на змах униз —
/// коли є непорожня назва, примітка або чернетки нагадувань. Текст без чернеток — «Перемикач не збережеться.», з
/// чернетками — «Перемикач і N нагадування не збережуться.». Зміна лише кольору чи значка, як і назва, яку набрали й
/// стерли, — не привід перепитувати: «Скасувати» і змах униз закривають вікно одразу.
///
/// Панель з чернетками й саму панель (кнопки, порядок, «Продовжити редагування», «Не зберігати») перевіряють
/// `AddSwitchRemindersUITests` і `expectDiscardPanel`; тут — що саме вмикає панель. Назва чи примітка з самих
/// пробілів не рахується — панелі немає (рішення 2026-12-14); це перевіряє модульний `NewSwitchFormBlankTextTests`.
final class AddSwitchDiscardPanelUITests: XCTestCase {
    /// Скільки чекати, щоб переконатися, що чогось НЕ сталося.
    private let quietPeriod: TimeInterval = 3
    private let switchName = "Газ горить"
    private let note = "На кухні"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Назва чи примітка — панель

    /// Назва «Газ горить» (без чернеток) → «Скасувати» → панель «Перемикач не збережеться.» → «Продовжити редагування» →
    /// панель зникла, вікно на місці з назвою.
    @MainActor
    func testCancelWithNameOnlyShowsPanelAndKeepEditingKeepsName() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.typeAddSwitchName(switchName)

        app.tapAddSwitchCancel()

        expectDiscardPanel(.addSwitch, message: DiscardPanelText.switchOnly, in: app)
        app.addSwitchKeepEditingButton.tap()
        XCTAssertTrue(app.addSwitchDiscardPanel.waitForNonExistence(timeout: uiTimeout), "Панель не зникла після «Продовжити редагування»")
        XCTAssertTrue(stays(app.addSwitchNameField, withoutBecoming: "exists == false", for: quietPeriod),
                      "«Продовжити редагування» закрило вікно «Новий перемикач»")
        XCTAssertEqual(app.addSwitchNameField.value as? String, switchName, "Назва загубилася після «Продовжити редагування»")
    }

    /// Лише примітка «На кухні» (назва порожня, клавіатура ще відкрита) → «Скасувати» → панель «Перемикач не
    /// збережеться.» → «Не зберігати» → вікно закрилося, список порожній → нове вікно — примітка порожня.
    @MainActor
    func testCancelWithNoteOnlyShowsPanelAndDiscardCloses() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        let field = app.addSwitchNoteField
        app.revealInAddSwitchSheet(field)
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: uiTimeout), "Натискання на «Примітку» не відкрило клавіатуру")
        field.typeText(note)
        XCTAssertTrue(waitForValue(note, of: field), "У «Примітці» «\(field.value as? String ?? "nil")» замість «\(note)»")
        XCTAssertTrue(waitForKeyboardSettled(before: app.addSwitchCancelButton, in: app),
                      "Клавіатура не виїхала чи «Скасувати» не зупинилася перед натисканням")

        app.tapAddSwitchCancel()

        expectDiscardPanel(.addSwitch, message: DiscardPanelText.switchOnly, in: app)
        app.addSwitchDiscardButton.tap()
        XCTAssertTrue(app.addSwitchNameField.waitForNonExistence(timeout: uiTimeout), "«Не зберігати» не закрило вікно «Новий перемикач»")
        XCTAssertTrue(waitUntilHittable(app.addSwitchButton), "Список не показано після «Не зберігати»")
        XCTAssertEqual(app.cells.count, 0, "Після «Не зберігати» у списку з'явився перемикач")

        app.openAddSwitchScreen()
        let newNote = app.addSwitchNoteField
        XCTAssertTrue(waitForCondition { !((newNote.value as? String) ?? "").contains(self.note) },
                      "У новому вікні лишилася примітка з відкинутого: «\(newNote.value as? String ?? "nil")»")
    }

    /// Назва «Газ горить» (без чернеток) → змах униз → вікно не закрилося, поверх — панель «Перемикач не збережеться.»
    /// → «Продовжити редагування» → вікно на місці з назвою.
    @MainActor
    func testSwipeDownWithNameOnlyShowsPanel() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.typeAddSwitchName(switchName)

        app.swipeDownAddSwitchSheet()

        expectAddSwitchPanelAfterSwipe(DiscardPanelText.switchOnly, in: app)
        app.addSwitchKeepEditingButton.tap()
        XCTAssertTrue(app.addSwitchDiscardPanel.waitForNonExistence(timeout: uiTimeout), "Панель не зникла після «Продовжити редагування»")
        XCTAssertTrue(waitUntilHittable(app.addSwitchSaveButton), "Вікно «Новий перемикач» не на місці після «Продовжити редагування»")
        XCTAssertEqual(app.addSwitchNameField.value as? String, switchName, "Назва загубилася після «Продовжити редагування»")
    }

    /// Чернетка (без назви) → змах униз → панель «Перемикач і 1 нагадування не збережуться.» → «Не зберігати» → вікно
    /// закрилося, у списку нічого.
    @MainActor
    func testSwipeDownWithDraftShowsPanelAndDiscardCloses() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.addDraftReminderOnAddSwitchScreen()

        app.swipeDownAddSwitchSheet()

        expectAddSwitchPanelAfterSwipe("Перемикач і 1 нагадування не збережуться.", in: app)
        app.addSwitchDiscardButton.tap()
        XCTAssertTrue(app.addSwitchNameField.waitForNonExistence(timeout: uiTimeout), "«Не зберігати» не закрило вікно «Новий перемикач»")
        XCTAssertTrue(waitUntilHittable(app.addSwitchButton), "Список не показано після «Не зберігати»")
        XCTAssertEqual(app.cells.count, 0, "Після «Не зберігати» у списку з'явився перемикач")
    }

    /// Чернетка → «Скасувати» → панель → «натискання» сповіщення перемикача «Праска» → панель і вікно «Новий
    /// перемикач» на місці (незбережені зміни, `tracksUnsavedChanges`), екран «Праска» не відкрився.
    @MainActor
    func testNotificationTapWithPanelOpenKeepsPanel() throws {
        let other = "Праска"
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationTapOnActivate, other])
        app.addSwitch(named: other)
        app.openAddSwitchScreen()
        app.addDraftReminderOnAddSwitchScreen()
        app.tapAddSwitchCancel()
        expectDiscardPanel(reminderWord: "1 нагадування", in: app)

        simulateNotificationTap(in: app)

        XCTAssertTrue(stays(app.addSwitchDiscardPanel, withoutBecoming: "exists == false", for: quietPeriod),
                      "Натискання сповіщення закрило панель «Не зберігати»")
        XCTAssertTrue(app.addSwitchNameField.exists, "Натискання сповіщення закрило вікно «Новий перемикач»")
        XCTAssertFalse(app.buttons.matching(identifier: AccessibilityID.switchNameButton)
                           .matching(NSPredicate(format: "label == %@", other)).firstMatch.exists,
                       "Натискання сповіщення відкрило екран «\(other)» з-під вікна з незбереженими змінами")
        XCTAssertTrue(waitUntilHittable(app.addSwitchKeepEditingButton), "Після натискання сповіщення панель не можна натиснути")
    }

    // MARK: - Без назви, примітки й чернеток — одразу закривається

    /// Змінено лише колір («Корал») і значок («Вогонь») → «Скасувати» → вікно закрилося одразу, без панелі.
    @MainActor
    func testCancelWithOnlyColorAndIconChangedClosesWithoutPanel() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        chooseColorAndIcon(in: app)

        app.tapAddSwitchCancel()

        expectAddSwitchClosedWithoutPanel(in: app, after: "«Скасувати» після зміни лише кольору й значка")
    }

    /// Змінено лише колір і значок → змах униз → вікно закрилося одразу, без панелі.
    @MainActor
    func testSwipeDownWithOnlyColorAndIconChangedCloses() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        chooseColorAndIcon(in: app)

        app.swipeDownAddSwitchSheet()

        expectAddSwitchClosedWithoutPanel(in: app, after: "Змах униз після зміни лише кольору й значка")
    }

    /// Назву набрали й стерли (поле знову порожнє) → «Скасувати» → вікно закрилося одразу, без панелі.
    @MainActor
    func testCancelAfterNameErasedClosesWithoutPanel() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.typeAddSwitchName(switchName)
        let field = app.addSwitchNameField
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: uiTimeout), "Натискання на «Назву» не відкрило клавіатуру")
        field.clearText()
        field.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: uiTimeout), "Клавіатура не сховалася")
        // Порожній `UITextField` віддає як значення підказку («Наприклад, …»).
        XCTAssertTrue(waitForCondition { (field.value as? String).map { $0.isEmpty || $0 == field.placeholderValue } ?? true },
                      "Назву не стерто: «\(field.value as? String ?? "nil")»")

        app.tapAddSwitchCancel()

        expectAddSwitchClosedWithoutPanel(in: app, after: "«Скасувати» після стертої назви")
    }

    // MARK: - Кроки й перевірки

    /// Обирає колір «Корал» і значок «Вогонь» (за замовчуванням — «Бурштин» і «Позначка»).
    @MainActor
    private func chooseColorAndIcon(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        for (identifier, what) in [(AccessibilityID.toneOption("coral"), "колір «Корал»"), (AccessibilityID.iconOption("flame"), "значок «Вогонь»")] {
            let option = app.buttons[identifier]
            app.revealInAddSwitchSheet(option, file: file, line: line)
            option.tap()
            XCTAssertTrue(waitForSelected(option), "Натискання не обрало \(what)", file: file, line: line)
        }
    }

    /// Після змаху вікно «Новий перемикач» не закрилося, а поверх — його панель з текстом `message`.
    @MainActor
    private func expectAddSwitchPanelAfterSwipe(_ message: String, in app: XCUIApplication,
                                                file: StaticString = #filePath, line: UInt = #line) {
        let appeared = app.addSwitchDiscardPanel.waitForExistence(timeout: uiTimeout)
        XCTAssertTrue(app.addSwitchNameField.exists, "Змах униз закрив вікно «Новий перемикач» з введеним", file: file, line: line)
        XCTAssertTrue(appeared, "Змах униз з введеним не показав панель «Не зберігати» (вікно лише повернулося на місце)",
                      file: file, line: line)
        expectDiscardPanel(.addSwitch, message: message, in: app, file: file, line: line)
    }

    /// Вікно «Новий перемикач» закрилося, панелі не було, видно список.
    @MainActor
    private func expectAddSwitchClosedWithoutPanel(in app: XCUIApplication, after action: String,
                                                   file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.addSwitchNameField.waitForNonExistence(timeout: uiTimeout), "\(action) не закрило вікно «Новий перемикач»",
                      file: file, line: line)
        XCTAssertFalse(app.addSwitchDiscardPanel.exists, "\(action) показало панель", file: file, line: line)
        XCTAssertTrue(waitUntilHittable(app.addSwitchButton), "Після \(action) не видно списку", file: file, line: line)
    }
}
