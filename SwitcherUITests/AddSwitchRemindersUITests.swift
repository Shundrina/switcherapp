import XCTest

/// Нагадування у вікні «Новий перемикач» (етап 3, гілка 3; BACKLOG.md — «Погоджено 2026-12-11»):
/// - розділ «Нагадування» після «Значок» і перед «Вигляд у списку»: «Додати нагадування», під нею, поки чернеток
///   немає, — «Необов'язково. Нагадаю, якщо забудете перемкнути.»; чернетки — такі самі рядки, як на екрані
///   перемикача;
/// - вікно правила — аркушем поверх, з «Зберегти»; назва в прикладі сповіщення — з форми (без назви — заглушка),
///   стан — завжди «вимкнено»;
/// - чернетки записуються разом із перемикачем лише на «Додати»; «Скасувати» з чернетками — своя панель знизу поверх
///   вікна (не системне меню): «Перемикач і N нагадування не збережуться.» / головна «Продовжити редагування» (пігулка
///   `ink`) / «Не зберігати» червоним текстом, свайп униз по панелі — як «Продовжити редагування»; свайп униз по
///   вікну з чернетками не закриває, а показує ту саму панель (рішення 2026-12-14; панель і для назви чи примітки
///   без чернеток — `AddSwitchDiscardPanelUITests`); чернетки — незбережені зміни для натискання сповіщення, а після «Не зберігати»
///   натискання сповіщення знову відкриває екран перемикача;
/// - дозвіл питають, коли зберігають першу чернетку; без дозволу — «Не прийде» в рядках чернеток і картка на
///   головному після «Додати»; з дозволом — рядок «Затисніть сповіщення…» під чернетками.
/// Тексти панелі, множина, умова рядка «Затисніть…» і запис чернеток — у модульних `NewSwitchRemindersTests`;
/// панель на великому шрифті (цілі слова, обидві кнопки можна натиснути, порядок кнопок стовпцем) —
/// `AddSwitchDiscardPanelLargeTextUITests`; панель після «Скасувати» з відкритою клавіатурою —
/// `AddSwitchDiscardPanelKeyboardUITests`.
final class AddSwitchRemindersUITests: XCTestCase {
    /// Скільки чекати, щоб переконатися, що чогось НЕ сталося.
    private let quietPeriod: TimeInterval = 3
    private let switchName = "Газ горить"
    private let defaultRowOn = "Через 30 хв, коли увімкнено · 2 рази кожні 10 хв"
    private let defaultRowOff = "Через 30 хв, коли вимкнено · 2 рази кожні 10 хв"
    private let optionalNote = "Необов'язково. Нагадаю, якщо забудете перемкнути."
    private let notDelivered = "Не прийде"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Розділ

    /// Вікно «Новий перемикач»: «Додати нагадування» нижче за значки й вище за «Вигляд у списку», рядків немає, під
    /// кнопкою — речення «Необов'язково…» → перша чернетка → один рядок «Через 30 хв, коли увімкнено · 2 рази кожні
    /// 10 хв», речення зникло, вікно «Новий перемикач» відкрите.
    @MainActor
    func testSectionShowsOptionalNoteUntilFirstDraft() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()

        let add = app.buttons[AccessibilityID.addReminderButton]
        XCTAssertTrue(add.waitForExistence(timeout: uiTimeout), "У вікні «Новий перемикач» немає «Додати нагадування»")
        XCTAssertEqual(plainText(add.label), "Додати нагадування")
        let icon = app.buttons[AccessibilityID.iconOption("checkmark")]
        XCTAssertTrue(icon.exists, "Немає значка «Позначка» у виборі значка")
        XCTAssertGreaterThan(add.frame.minY, icon.frame.maxY, "Розділ «Нагадування» не після «Значок»")
        let preview = app.anyElement(AccessibilityID.addSwitchPreview)
        XCTAssertTrue(preview.waitForExistence(timeout: uiTimeout), "Немає розділу «Вигляд у списку» на звичайному шрифті")
        XCTAssertLessThanOrEqual(add.frame.maxY, preview.frame.minY + layoutTolerance, "Розділ «Нагадування» не перед «Вигляд у списку»")
        XCTAssertEqual(app.reminderRowLabels, [], "У новому вікні вже є рядки нагадувань")

        let note = app.anyElement(AccessibilityID.addSwitchRemindersNote)
        XCTAssertTrue(note.waitForExistence(timeout: uiTimeout), "Під «Додати нагадування» немає речення «Необов'язково…»")
        XCTAssertEqual(plainText(note.label), optionalNote)
        XCTAssertGreaterThanOrEqual(note.frame.minY, add.frame.maxY - layoutTolerance, "Речення «Необов'язково…» не під кнопкою")

        app.addDraftReminderOnAddSwitchScreen()

        XCTAssertTrue(waitForCondition { app.reminderRowLabels == [self.defaultRowOn] },
                      "Рядок чернетки: \(app.reminderRowLabels)")
        XCTAssertTrue(note.waitForNonExistence(timeout: uiTimeout), "Речення «Необов'язково…» лишилося після першої чернетки")
        XCTAssertTrue(app.addSwitchSaveButton.exists, "Вікно «Новий перемикач» закрилося")
    }

    /// Чернетка «коли вимкнено» → натискання її рядка → вікно правила з її значеннями («Коли вимкнено», 30) і
    /// «Видалити нагадування» → «Через» 45 → «Зберегти» → рядок оновився («Через 45 хв, коли вимкнено · …») →
    /// знову рядок → «Видалити нагадування» → чернетки немає, речення «Необов'язково…» повернулося.
    @MainActor
    func testDraftRowEditsAndDeletesDraft() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.addDraftReminderOnAddSwitchScreen(condition: "off")
        XCTAssertTrue(waitForCondition { app.reminderRowLabels == [self.defaultRowOff] }, "Рядок чернетки: \(app.reminderRowLabels)")

        openDraftRow(in: app)
        XCTAssertTrue(waitForSelected(app.buttons[AccessibilityID.reminderConditionOption("off")]),
                      "У вікні чернетки не обрано її «Коли вимкнено»")
        let amount = app.textFields[AccessibilityID.reminderAmountField]
        XCTAssertTrue(waitForValue("30", of: amount), "У вікні чернетки не її число 30: \(amount.value ?? "nil")")
        XCTAssertTrue(app.buttons[AccessibilityID.reminderDeleteButton].exists, "У вікні чернетки немає «Видалити нагадування»")
        // Біля правого краю: курсор стає в кінець тексту, тож `clearText()` стирає все.
        amount.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: uiTimeout), "Клавіатура не відкрилася")
        amount.clearText()
        amount.typeText("45")
        XCTAssertTrue(waitForValue("45", of: amount), "У полі «Через» «\(amount.value ?? "nil")» замість «45»")
        app.buttons[AccessibilityID.reminderAmountDoneButton].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: uiTimeout), "Клавіатура не сховалася після «Готово»")
        app.saveOpenReminder()

        XCTAssertTrue(app.addSwitchSaveButton.exists, "Після «Зберегти» закрилося вікно «Новий перемикач»")
        XCTAssertTrue(waitForCondition { app.reminderRowLabels == ["Через 45 хв, коли вимкнено · 2 рази кожні 10 хв"] },
                      "Рядок чернетки не оновився (чи додався новий): \(app.reminderRowLabels)")

        openDraftRow(in: app)
        let delete = app.buttons[AccessibilityID.reminderDeleteButton]
        XCTAssertTrue(delete.waitForExistence(timeout: uiTimeout), "У вікні чернетки немає «Видалити нагадування»")
        app.revealInReminderSheet(delete)
        delete.tap()
        XCTAssertTrue(delete.waitForNonExistence(timeout: uiTimeout), "Вікно правила не закрилося після «Видалити нагадування»")

        XCTAssertTrue(app.addSwitchSaveButton.exists, "«Видалити нагадування» закрило й вікно «Новий перемикач»")
        XCTAssertTrue(waitForCondition { app.reminderRowLabels.isEmpty }, "Чернетка лишилася: \(app.reminderRowLabels)")
        XCTAssertTrue(app.anyElement(AccessibilityID.addSwitchRemindersNote).waitForExistence(timeout: uiTimeout),
                      "Без чернеток не повернулося речення «Необов'язково…»")
    }

    // MARK: - «Додати»

    /// Назва → чернетка «коли вимкнено» → рядок у розділі → «Додати» → рядок перемикача в списку, нагадування
    /// заплановано (новий перемикач вимкнений: 30, 40 і 50 хв) → на екрані перемикача — те саме правило.
    @MainActor
    func testDraftIsSavedWithSwitchOnAdd() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.typeAddSwitchName(switchName)
        app.addDraftReminderOnAddSwitchScreen(condition: "off")
        XCTAssertTrue(waitForCondition { app.reminderRowLabels == [self.defaultRowOff] }, "Рядок чернетки: \(app.reminderRowLabels)")

        app.confirmAddSwitch()

        XCTAssertTrue(app.row(named: switchName).waitForExistence(timeout: uiTimeout), "Рядок «\(switchName)» не з'явився в списку")
        let probe = app.anyElement(AccessibilityID.pendingRemindersProbe)
        XCTAssertTrue(probe.waitForExistence(timeout: uiTimeout), "Немає елемента pendingRemindersProbe (тестовий режим)")
        XCTAssertTrue(waitForValue("Вимкнено вже 30 хв\nВимкнено вже 40 хв\nВимкнено вже 50 хв", of: probe),
                      "Після «Додати» нагадування не заплановано: «\(probe.value as? String ?? "nil")»")

        app.openSwitch(named: switchName)
        XCTAssertTrue(waitForCondition { app.reminderRowLabels == [self.defaultRowOff] },
                      "На екрані перемикача правила з чернетки немає: \(app.reminderRowLabels)")
    }

    // MARK: - «Скасувати»: своя панель

    /// Назва й чернетка → «Скасувати» → своя панель знизу поверх вікна (не системне меню): «Перемикач і 1 нагадування
    /// не збережуться.», «Не зберігати», «Продовжити редагування» → «Продовжити редагування» → панель зникла, вікно на
    /// місці, назва й рядок чернетки теж.
    @MainActor
    func testCancelWithDraftsShowsPanelAndKeepEditingKeepsEverything() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.typeAddSwitchName(switchName)
        app.addDraftReminderOnAddSwitchScreen()

        app.tapAddSwitchCancel()

        expectDiscardPanel(reminderWord: "1 нагадування", in: app)
        app.addSwitchKeepEditingButton.tap()

        XCTAssertTrue(app.addSwitchDiscardPanel.waitForNonExistence(timeout: uiTimeout), "Панель не зникла після «Продовжити редагування»")
        XCTAssertTrue(stays(app.addSwitchSaveButton, withoutBecoming: "exists == false", for: quietPeriod),
                      "«Продовжити редагування» закрило вікно «Новий перемикач»")
        XCTAssertEqual(app.reminderRowLabels, [defaultRowOn], "Чернетка загубилася після «Продовжити редагування»")
        XCTAssertEqual(app.addSwitchNameField.value as? String, switchName, "Назва загубилася після «Продовжити редагування»")
    }

    /// Звичайний шрифт: панель — невеликий аркуш знизу, поверх вікна «Новий перемикач»: верх панелі в нижній половині
    /// екрана, низ — біля низу екрана; над панеллю видно вікно «Новий перемикач» (його заголовок-кнопки на місці).
    @MainActor
    func testDiscardPanelIsSmallSheetAtBottom() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.addDraftReminderOnAddSwitchScreen()

        app.tapAddSwitchCancel()
        expectDiscardPanel(reminderWord: "1 нагадування", in: app)

        let screen = app.windows.element(boundBy: 0).frame
        let panel = app.addSwitchDiscardPanel.frame
        XCTAssertGreaterThanOrEqual(panel.minY, screen.midY, "Панель не невелика: верх \(panel.minY), середина екрана \(screen.midY)")
        XCTAssertGreaterThanOrEqual(panel.maxY, screen.maxY - 120, "Панель не знизу: низ \(panel.maxY), екран до \(screen.maxY)")
        XCTAssertTrue(app.addSwitchCancelButton.exists, "Під панеллю немає вікна «Новий перемикач»")
        XCTAssertLessThan(app.addSwitchCancelButton.frame.maxY, panel.minY, "Панель закриває верх вікна «Новий перемикач»")
    }

    /// Чернетка → «Скасувати» → панель → свайп униз по панелі → панель зникла, як від «Продовжити редагування»: вікно
    /// «Новий перемикач» не закрилося (свайп не пройшов до нього), рядок чернетки на місці → знову «Скасувати» → панель
    /// знову з'являється (повторна дія).
    @MainActor
    func testSwipeDownPanelKeepsEditing() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.typeAddSwitchName(switchName)
        app.addDraftReminderOnAddSwitchScreen()
        app.tapAddSwitchCancel()
        expectDiscardPanel(reminderWord: "1 нагадування", in: app)

        app.swipeDownDiscardPanel()

        XCTAssertTrue(app.addSwitchDiscardPanel.waitForNonExistence(timeout: uiTimeout), "Панель не зникла після свайпу вниз")
        XCTAssertTrue(stays(app.addSwitchNameField, withoutBecoming: "exists == false", for: quietPeriod),
                      "Свайп униз по панелі закрив вікно «Новий перемикач»")
        XCTAssertTrue(waitUntilHittable(app.addSwitchSaveButton), "Вікно «Новий перемикач» не повернулося після свайпу по панелі")
        XCTAssertEqual(app.reminderRowLabels, [defaultRowOn], "Чернетка загубилася після свайпу по панелі")
        XCTAssertEqual(app.addSwitchNameField.value as? String, switchName, "Назва загубилася після свайпу по панелі")

        app.tapAddSwitchCancel()
        expectDiscardPanel(reminderWord: "1 нагадування", in: app)
    }

    /// Назва й чернетка → «Скасувати» → «Не зберігати» → панель і вікно закрилися, перемикача в списку немає → нове
    /// вікно «Новий перемикач» — без чернеток, з реченням «Необов'язково…».
    @MainActor
    func testDiscardClosesWithoutSavingAndNextWindowIsClean() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.typeAddSwitchName(switchName)
        app.addDraftReminderOnAddSwitchScreen()

        app.tapAddSwitchCancel()
        expectDiscardPanel(reminderWord: "1 нагадування", in: app)
        app.addSwitchDiscardButton.tap()

        XCTAssertTrue(app.addSwitchNameField.waitForNonExistence(timeout: uiTimeout), "«Не зберігати» не закрило вікно «Новий перемикач»")
        XCTAssertFalse(app.addSwitchDiscardPanel.exists, "Після «Не зберігати» лишилася панель")
        XCTAssertTrue(waitUntilHittable(app.addSwitchButton), "Список не показано після «Не зберігати»")
        XCTAssertFalse(app.row(named: switchName).exists, "Перемикач «\(switchName)» створився після «Не зберігати»")

        app.openAddSwitchScreen()
        XCTAssertTrue(app.anyElement(AccessibilityID.addSwitchRemindersNote).waitForExistence(timeout: uiTimeout),
                      "У новому вікні немає речення «Необов'язково…» — лишилися старі чернетки?")
        XCTAssertEqual(app.reminderRowLabels, [], "У новому вікні лишилися чернетки з відкинутого")
    }

    /// Без назви, примітки й чернеток «Скасувати» закриває вікно одразу, без панелі → те саме після чернетки, яку
    /// видалили: рядків немає (і назви з приміткою немає) — панелі немає. З назвою чи приміткою панель є (рішення
    /// 2026-12-14) — це перевіряє `AddSwitchDiscardPanelUITests`.
    @MainActor
    func testCancelWithoutChangesClosesAtOnceWithoutPanel() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()

        app.tapAddSwitchCancel()

        XCTAssertTrue(app.addSwitchNameField.waitForNonExistence(timeout: uiTimeout), "«Скасувати» без змін не закрило вікно")
        XCTAssertFalse(app.addSwitchDiscardPanel.exists, "Без змін «Скасувати» показало панель")
        XCTAssertTrue(waitUntilHittable(app.addSwitchButton), "Список не показано після «Скасувати»")

        app.openAddSwitchScreen()
        app.addDraftReminderOnAddSwitchScreen()
        openDraftRow(in: app)
        let delete = app.buttons[AccessibilityID.reminderDeleteButton]
        app.revealInReminderSheet(delete)
        delete.tap()
        XCTAssertTrue(waitForCondition { app.reminderRowLabels.isEmpty }, "Чернетка лишилася: \(app.reminderRowLabels)")

        app.tapAddSwitchCancel()

        XCTAssertTrue(app.addSwitchNameField.waitForNonExistence(timeout: uiTimeout),
                      "«Скасувати» після видалення єдиної чернетки не закрило вікно")
        XCTAssertFalse(app.addSwitchDiscardPanel.exists, "Після видалення чернетки «Скасувати» показало панель")
    }

    /// Без змін свайп униз закриває вікно (жест справний) → знову «+» → чернетка → свайп униз не закриває, а показує
    /// панель «Перемикач і 1 нагадування не збережуться.» (рішення 2026-12-14, як «Скасувати») → «Продовжити
    /// редагування» → вікно й рядок на місці.
    @MainActor
    func testSwipeDownClosesWithoutChangesAndAsksWithDrafts() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.swipeDownAddSwitchSheet()
        XCTAssertTrue(app.addSwitchNameField.waitForNonExistence(timeout: uiTimeout),
                      "Свайп униз не закрив вікно без чернеток — жест тесту не діє")
        XCTAssertTrue(waitUntilHittable(app.addSwitchButton), "Список не показано після свайпу")

        app.openAddSwitchScreen()
        app.addDraftReminderOnAddSwitchScreen()
        app.swipeDownAddSwitchSheet()

        XCTAssertTrue(app.addSwitchNameField.exists, "Свайп униз закрив вікно з чернеткою")
        expectDiscardPanel(reminderWord: "1 нагадування", in: app)
        app.addSwitchKeepEditingButton.tap()
        XCTAssertTrue(app.addSwitchDiscardPanel.waitForNonExistence(timeout: uiTimeout), "Панель не зникла після «Продовжити редагування»")
        XCTAssertTrue(stays(app.addSwitchNameField, withoutBecoming: "exists == false", for: quietPeriod),
                      "Після свайпу й «Продовжити редагування» вікно з чернеткою закрилося")
        XCTAssertTrue(waitUntilHittable(app.addSwitchSaveButton), "Вікно «Новий перемикач» не повернулося на місце після свайпу")
        XCTAssertEqual(app.reminderRowLabels, [defaultRowOn], "Чернетка загубилася після свайпу")
    }

    /// Застосунок з перемикачем «Газ горить»; у новому вікні нічого не введено, лише чернетка → «натискання»
    /// сповіщення «Газ горить» → вікно «Новий перемикач» на місці з чернеткою, екран «Газ горить» не відкрився.
    @MainActor
    func testNotificationTapKeepsAddScreenWithDrafts() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationTapOnActivate, switchName])
        app.addSwitch(named: switchName)
        app.openAddSwitchScreen()
        app.addDraftReminderOnAddSwitchScreen()

        tapNotification(in: app)

        XCTAssertTrue(stays(app.addSwitchSaveButton, withoutBecoming: "exists == false", for: quietPeriod),
                      "Натискання сповіщення закрило вікно «Новий перемикач» з чернеткою")
        XCTAssertEqual(app.reminderRowLabels, [defaultRowOn], "Чернетка загубилася після натискання сповіщення")
        let target = app.buttons.matching(identifier: AccessibilityID.switchNameButton)
            .matching(NSPredicate(format: "label == %@", switchName)).firstMatch
        XCTAssertFalse(target.exists, "Відкрився екран «\(switchName)», хоча у вікні є чернетка")
    }

    /// Застосунок з перемикачем «Газ горить» → вікно «Новий перемикач» з чернеткою → «Скасувати» → «Не зберігати» (з
    /// панелі, вкладеної у вікно) → вікно закрилося → «натискання» сповіщення «Газ горить» → відкрився екран «Газ
    /// горить». Незбережені зміни закритого вікна не лишилися в роутері: інакше натискання сповіщення назавжди нікуди не
    /// вело б.
    @MainActor
    func testNotificationTapOpensSwitchAfterDiscardingDrafts() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationTapOnActivate, switchName])
        app.addSwitch(named: switchName)
        app.openAddSwitchScreen()
        app.addDraftReminderOnAddSwitchScreen()
        app.tapAddSwitchCancel()
        expectDiscardPanel(reminderWord: "1 нагадування", in: app)
        app.addSwitchDiscardButton.tap()
        XCTAssertTrue(app.addSwitchNameField.waitForNonExistence(timeout: uiTimeout), "«Не зберігати» не закрило вікно «Новий перемикач»")
        XCTAssertTrue(waitUntilHittable(app.addSwitchButton), "Список не показано після «Не зберігати»")

        tapNotification(in: app)

        let target = app.buttons.matching(identifier: AccessibilityID.switchNameButton)
            .matching(NSPredicate(format: "label == %@", switchName)).firstMatch
        XCTAssertTrue(waitUntilHittable(target),
                      "Після «Не зберігати» натискання сповіщення не відкрило екран «\(switchName)» — роутер досі бачить незбережені зміни закритого вікна?")
    }

    // MARK: - Дозвіл

    /// Дозволу ще не питали, відповідь буде «Не дозволяти»: «Додати нагадування» → у вікні правила смужки «не
    /// прийде» немає (не питали) → «Скасувати» правило → знову «Додати нагадування» → смужки так і немає →
    /// «Зберегти» → у рядку чернетки «Не прийде» ще у вікні «Новий перемикач»: спитали саме при збереженні чернетки.
    @MainActor
    func testPermissionIsAskedWhenFirstDraftIsSaved() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsAskDenies])
        app.openAddSwitchScreen()
        app.typeAddSwitchName(switchName)
        let strip = app.anyElement(AccessibilityID.reminderEditorDisabledNotice)

        app.openNewReminderFromAddSwitchScreen()
        XCTAssertTrue(stays(strip, withoutBecoming: "exists == true", for: quietPeriod),
                      "Дозвіл спитали вже при відкритті вікна правила")
        app.buttons[AccessibilityID.reminderEditorCancelButton].tap()
        XCTAssertTrue(app.buttons[AccessibilityID.reminderEditorSaveButton].waitForNonExistence(timeout: uiTimeout),
                      "Вікно правила не закрилося після «Скасувати»")

        app.openNewReminderFromAddSwitchScreen()
        XCTAssertTrue(stays(strip, withoutBecoming: "exists == true", for: quietPeriod),
                      "Дозвіл спитали, хоча чернетку скасували, не зберігши")
        app.saveOpenReminder()

        XCTAssertTrue(app.addSwitchSaveButton.exists, "Вікно «Новий перемикач» закрилося")
        XCTAssertTrue(
            waitForCondition {
                let labels = app.reminderRowLabels
                return labels.count == 1 && labels[0].hasPrefix(self.defaultRowOn)
                    && labels[0].dropFirst(self.defaultRowOn.count).contains(self.notDelivered)
            },
            "Після збереження першої чернетки дозвіл не спитали (у рядку немає «Не прийде»): \(app.reminderRowLabels)"
        )
    }

    /// Дозвіл відмовлено: чернетка → у рядку «Не прийде», у вікні «Новий перемикач» немає ні картки «Нагадування не
    /// прийдуть», ні рядка «Затисніть…» → «Додати» → на головному картка «Нагадування не прийдуть».
    @MainActor
    func testWithoutPermissionDraftSaysNotDeliveredAndMainCardAppearsAfterAdd() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsDenied])
        app.openAddSwitchScreen()
        app.typeAddSwitchName(switchName)
        app.addDraftReminderOnAddSwitchScreen()

        let labels = app.reminderRowLabels
        XCTAssertEqual(labels.count, 1, "Рядки: \(labels)")
        XCTAssertTrue(labels.first.map { $0.hasPrefix(defaultRowOn) && $0.dropFirst(defaultRowOn.count).contains(notDelivered) } ?? false,
                      "У рядку чернетки немає «Не прийде» після тексту правила: \(labels)")
        XCTAssertTrue(stays(app.notificationsDisabledCard, withoutBecoming: "exists == true", for: quietPeriod),
                      "У вікні «Новий перемикач» картка «Нагадування не прийдуть»")
        XCTAssertFalse(app.anyElement(AccessibilityID.addSwitchActionsHint).exists,
                       "Без дозволу під чернетками рядок «Затисніть сповіщення…»")

        app.confirmAddSwitch()

        XCTAssertTrue(app.row(named: switchName).waitForExistence(timeout: uiTimeout), "Рядок «\(switchName)» не з'явився в списку")
        XCTAssertTrue(app.notificationsDisabledCard.waitForExistence(timeout: uiTimeout),
                      "Після «Додати» на головному немає картки «Нагадування не прийдуть»")
    }

    /// Дозвіл відмовлено, «Праска» з правилом, картку на головному відкладено «Не зараз» → новий перемикач з
    /// чернеткою → «Скасувати» → «Не зберігати» → картка на головному так і не повернулася: збережена, а потім
    /// відкинута чернетка — не нове правило.
    @MainActor
    func testDiscardedDraftKeepsMainCardDismissed() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsDenied])
        app.addSwitch(named: "Праска")
        app.openSwitch(named: "Праска")
        app.addReminderFromSwitchScreen()
        app.goBackToList()
        let notNow = app.buttons[AccessibilityID.notificationsDisabledCardNotNowButton]
        XCTAssertTrue(waitUntilHittable(notNow), "Немає «Не зараз» на головному")
        notNow.tap()
        XCTAssertTrue(app.notificationsDisabledCard.waitForNonExistence(timeout: uiTimeout), "Після «Не зараз» картка лишилася")

        app.openAddSwitchScreen()
        app.typeAddSwitchName(switchName)
        app.addDraftReminderOnAddSwitchScreen()
        app.tapAddSwitchCancel()
        expectDiscardPanel(reminderWord: "1 нагадування", in: app)
        app.addSwitchDiscardButton.tap()
        XCTAssertTrue(app.addSwitchNameField.waitForNonExistence(timeout: uiTimeout), "«Не зберігати» не закрило вікно")

        XCTAssertTrue(stays(app.notificationsDisabledCard, withoutBecoming: "exists == true", for: quietPeriod),
                      "Відкинута чернетка повернула картку на головний, хоча «Не зараз» діє до нового правила")
    }

    /// Дозвіл є: без чернеток рядка «Затисніть…» немає → чернетка (повтори кожні 10 хв) → під рядком чернетки
    /// «Затисніть сповіщення, щоб побачити кнопки «Перемкнути» і «Нагадати через 10 хв».».
    @MainActor
    func testActionsHintLineUnderDraftsWithPermission() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsAllowed])
        app.openAddSwitchScreen()
        let hint = app.anyElement(AccessibilityID.addSwitchActionsHint)
        XCTAssertTrue(app.buttons[AccessibilityID.addReminderButton].waitForExistence(timeout: uiTimeout),
                      "У вікні «Новий перемикач» немає «Додати нагадування»")
        XCTAssertFalse(hint.exists, "Рядок «Затисніть…» без жодної чернетки")

        app.addDraftReminderOnAddSwitchScreen()

        XCTAssertTrue(hint.waitForExistence(timeout: uiTimeout), "З дозволом під чернеткою немає рядка «Затисніть сповіщення…»")
        XCTAssertEqual(plainText(hint.label),
                       "Затисніть сповіщення, щоб побачити кнопки «Перемкнути» і «Нагадати через 10 хв».")
        let row = app.buttons.matching(identifier: AccessibilityID.reminderRow).element(boundBy: 0)
        XCTAssertGreaterThanOrEqual(hint.frame.minY, row.frame.maxY - layoutTolerance, "Рядок «Затисніть…» не під чернетками")
    }

    // MARK: - Вікно правила з вікна «Новий перемикач»

    /// Назви ще немає → «Додати нагадування» → вікно правила з кнопкою «Зберегти»; рядок прикладу сповіщення для
    /// VoiceOver — «Приклад сповіщення: назву ще не вказано, Увімкнено вже 30 хв» (на екрані — заглушка «Назва
    /// перемикача», див. `NewSwitchNotificationPreviewTests`).
    @MainActor
    func testRuleEditorWithoutNameUsesPlaceholder() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()

        app.openNewReminderFromAddSwitchScreen()

        XCTAssertEqual(app.buttons[AccessibilityID.reminderEditorSaveButton].label, "Зберегти")
        let preview = app.anyElement(AccessibilityID.reminderNotificationPreview)
        XCTAssertTrue(preview.waitForExistence(timeout: uiTimeout), "Немає рядка прикладу сповіщення")
        let expected = "Приклад сповіщення: назву ще не вказано, Увімкнено вже 30 хв"
        XCTAssertTrue(waitForCondition { plainText(preview.label) == expected },
                      "Рядок прикладу сповіщення без назви: «\(plainText(preview.label))»")
    }

    /// Назва «Газ горить» → «Додати нагадування» → «У певний час», «Завжди» → приклад сповіщення «Сповіщення: Газ
    /// горить · Зараз вимкнено»: назва — з форми, стан — завжди «вимкнено» (новий перемикач вимкнений), хоча картка-
    /// зразок у тестовому режимі показана ввімкненою.
    @MainActor
    func testRuleEditorTakesNameFromFormAndOffState() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.typeAddSwitchName(switchName)
        app.openNewReminderFromAddSwitchScreen()

        let atTime = app.buttons[AccessibilityID.reminderKindOption("atTime")]
        XCTAssertTrue(atTime.waitForExistence(timeout: uiTimeout), "Немає вибору «У певний час»")
        atTime.tap()
        XCTAssertTrue(waitForSelected(atTime), "Натискання не обрало «У певний час»")
        app.selectReminderCondition("always")
        let preview = app.anyElement(AccessibilityID.reminderNotificationPreview)
        XCTAssertTrue(preview.waitForExistence(timeout: uiTimeout), "Немає рядка прикладу сповіщення")
        app.revealInReminderSheet(preview)

        XCTAssertTrue(waitForNotificationPreview(switchName: switchName, body: "Зараз вимкнено", in: app),
                      "Рядок прикладу сповіщення: «\(notificationPreviewLabel(in: app))»")
    }

    /// Назва « Газ горить » з пробілами по краях → «Додати нагадування» → приклад сповіщення «Сповіщення: Газ горить ·
    /// Увімкнено вже 30 хв»: вікно «Новий перемикач» передає назву, як її збережуть (`form.savedName`), а не як набрано
    /// (`previewLine` сам назву не обрізає — `NewSwitchNotificationPreviewTests`).
    @MainActor
    func testRuleEditorPreviewTrimsFormName() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.typeAddSwitchName(" \(switchName) ")

        app.openNewReminderFromAddSwitchScreen()

        XCTAssertTrue(waitForNotificationPreview(switchName: switchName, body: "Увімкнено вже 30 хв", in: app),
                      "Рядок прикладу сповіщення: «\(notificationPreviewLabel(in: app))»")
    }

    /// Назва з самого пробілу (зберегти таку не можна) → «Додати нагадування» → приклад — як без назви: для VoiceOver
    /// «Приклад сповіщення: назву ще не вказано, Увімкнено вже 30 хв».
    @MainActor
    func testRuleEditorWithSpaceOnlyNameUsesPlaceholder() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.typeAddSwitchName(" ")

        app.openNewReminderFromAddSwitchScreen()

        let preview = app.anyElement(AccessibilityID.reminderNotificationPreview)
        XCTAssertTrue(preview.waitForExistence(timeout: uiTimeout), "Немає рядка прикладу сповіщення")
        let expected = "Приклад сповіщення: назву ще не вказано, Увімкнено вже 30 хв"
        XCTAssertTrue(waitForCondition { plainText(preview.label) == expected },
                      "Рядок прикладу сповіщення з назвою з пробілу: «\(plainText(preview.label))»")
    }

    // MARK: - Кроки

    /// Натискає перший рядок чернетки у вікні «Новий перемикач» і чекає на вікно правила.
    @MainActor
    private func openDraftRow(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let row = app.buttons.matching(identifier: AccessibilityID.reminderRow).element(boundBy: 0)
        app.revealInAddSwitchSheet(row, file: file, line: line)
        row.tap()
        XCTAssertTrue(app.buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
                      "Натискання на рядок чернетки не відкрило вікно правила", file: file, line: line)
    }

    /// «Натискання» сповіщення: застосунок іде у фон (кнопка «Додому») і повертається (тестовий хук
    /// `LaunchArgument.notificationTapOnActivate`, як у `NotificationTapUITests`).
    @MainActor
    private func tapNotification(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(waitForCondition { app.state != .runningForeground }, "Застосунок не пішов у фон", file: file, line: line)
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: uiTimeout), "Застосунок не повернувся з фону", file: file, line: line)
    }
}
