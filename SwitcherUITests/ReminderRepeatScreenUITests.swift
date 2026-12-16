import XCTest

/// Редизайн вікна правила (беклог «Переробити дизайн вікна нагадування», варіант Г): речення-підсумок угорі,
/// картка «Повторювати» з рядком «Налаштувати повтори», екран «Повтори» всередині аркуша із системною панеллю
/// навігації (рішення 2026-12-06: заголовок «Повтори», назад — системна кнопка «‹ Нагадування» або системний
/// свайп від лівого краю); на головному вікні системної панелі немає — своя шапка «Скасувати» / «Зберегти»,
/// і лише там; повернення назад змін не губить.
/// Тексти речення, значення рядка й пояснення перевіряють модульні тести `ReminderEditorSentenceTests`; тут —
/// перехід між екранами, збереження / скасування і те, що речення оновлюється наживо від натискань.
final class ReminderRepeatScreenUITests: XCTestCase {
    /// Скільки чекати, щоб переконатися, що чогось НЕ сталося.
    private let quietPeriod: TimeInterval = 3
    private let switchName = "Газ горить"
    private let defaultRow = "Через 30 хв, коли увімкнено · 2 рази кожні 10 хв"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Перехід

    /// Нове правило → «Налаштувати повтори» → екран «Повтори»: угорі те саме речення, що на головному вікні;
    /// поля повторів є (мітка поля кількості для VoiceOver — «Скільки разів після першого»); свого перемикача
    /// «Повторювати» немає; «Скасувати» / «Зберегти» не видно; пояснення
    /// «Повтори прийдуть через 10 і 20 хв…» → «Поки не перемкну» → пояснення «Перемикання зупиняє повтори.» →
    /// «‹ Нагадування» → головне вікно: «Зберегти» є, полів повторів немає, рядок «Налаштувати повтори» —
    /// «кожні 10 хв, поки не перемкну».
    @MainActor
    func testRepeatScreenOpensFromRowAndBackReturns() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        let mainSummary = app.anyElement(AccessibilityID.reminderSummary)
        let defaultSentence = "Нагадаю через 30 хв, якщо досі увімкнено, а далі ще 2 рази кожні 10 хв."
        XCTAssertTrue(waitForPlainLabel(defaultSentence, of: mainSummary), "Речення на головному вікні: «\(label(of: mainSummary))»")

        app.openReminderRepeatSettings()
        let repeatSummary = app.anyElement(AccessibilityID.reminderRepeatSummary)
        XCTAssertTrue(waitForPlainLabel(defaultSentence, of: repeatSummary), "Речення на екрані «Повтори»: «\(label(of: repeatSummary))»")
        XCTAssertTrue(countOption("count", in: app).waitForExistence(timeout: uiTimeout), "На екрані «Повтори» немає «Скільки разів»")
        XCTAssertTrue(intervalField(in: app).exists, "На екрані «Повтори» немає поля «Кожні»")
        // VoiceOver читає поле кількості разом зі змістом підпису поруч (сам підпис прихований від VoiceOver).
        XCTAssertTrue(countField(in: app).waitForExistence(timeout: uiTimeout), "На екрані «Повтори» немає поля кількості")
        XCTAssertEqual(countField(in: app).label, "Скільки разів після першого", "Мітка поля кількості для VoiceOver")
        let toggle = app.switches[AccessibilityID.reminderRepeatToggle]
        XCTAssertFalse(toggle.exists && toggle.isHittable, "На екрані «Повтори» є свій перемикач «Повторювати»")
        let save = app.buttons[AccessibilityID.reminderEditorSaveButton]
        let cancel = app.buttons[AccessibilityID.reminderEditorCancelButton]
        XCTAssertFalse(save.exists && save.isHittable, "На екрані «Повтори» видно «Зберегти» — вона лише на головному вікні")
        XCTAssertFalse(cancel.exists && cancel.isHittable, "На екрані «Повтори» видно «Скасувати» — вона лише на головному вікні")
        XCTAssertTrue(app.reminderRepeatBackButton.waitForExistence(timeout: uiTimeout),
                      "Немає системної кнопки «‹ Нагадування» на панелі навігації (панелі: \(app.navigationBarsDescription))")

        let explanation = app.anyElement(AccessibilityID.reminderRepeatExplanation)
        XCTAssertTrue(
            waitForPlainLabel("Повтори прийдуть через 10 і 20 хв після першого нагадування. Перемикання зупиняє їх.", of: explanation),
            "Пояснення: «\(label(of: explanation))»"
        )
        let untilToggled = countOption("untilToggled", in: app)
        app.revealInReminderSheet(untilToggled)
        select(untilToggled, what: "«Поки не перемкну»")
        XCTAssertTrue(waitForPlainLabel("Перемикання зупиняє повтори.", of: explanation), "Пояснення для «Поки не перемкну»: «\(label(of: explanation))»")

        app.closeReminderRepeatSettings()
        XCTAssertTrue(countOption("count", in: app).waitForNonExistence(timeout: uiTimeout), "Після «‹ Нагадування» лишилися поля повторів")
        XCTAssertTrue(waitForRepeatSettingsValue("кожні 10 хв, поки не перемкну", in: app),
                      "Рядок «Налаштувати повтори»: «\(app.reminderRepeatSettingsRow.plainLabelAndValue)»")
    }

    /// Нове правило → головне вікно: системної панелі навігації немає, лише своя шапка «Скасувати» / «Зберегти» →
    /// «Налаштувати повтори» → екран «Повтори»: системна панель навігації з заголовком «Повтори» і кнопкою
    /// «‹ Нагадування»; свого заголовка й своєї кнопки назад у вмісті екрана немає → «‹ Нагадування» → головне
    /// вікно знову без системної панелі, «Скасувати» / «Зберегти» на місці → знову «Повтори» → свайп від лівого
    /// краю → те саме.
    @MainActor
    func testRepeatScreenHasSystemNavigationBarAndEditorHasOwnHeader() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        app.expectReminderEditorOwnHeaderOnly()

        app.openReminderRepeatSettings()
        app.expectReminderRepeatSystemNavigationBar()

        app.closeReminderRepeatSettings()
        app.expectReminderEditorOwnHeaderOnly()

        app.openReminderRepeatSettings()
        app.expectReminderRepeatSystemNavigationBar()
        app.swipeBackFromLeftEdge()
        XCTAssertTrue(app.reminderRepeatScreen.waitForNonExistence(timeout: uiTimeout),
                      "Свайп від лівого краю не закрив екран «Повтори»")
        app.expectReminderEditorOwnHeaderOnly()
    }

    /// Нове правило → «Налаштувати повтори» → кількість 5 → на екрані системна панель навігації → свайп від лівого
    /// краю екрана вправо (системний жест «назад», як на інших екранах) → екран «Повтори» закрився, аркуш правила не закрився: головне вікно
    /// на місці («Зберегти» є), рядок «Налаштувати повтори» — «5 разів кожні 10 хв» (зміна не загубилася).
    @MainActor
    func testSwipeFromLeftEdgeReturnsFromRepeatScreen() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        app.openReminderRepeatSettings()
        replaceText(in: countField(in: app), named: "поля кількості", with: "5", done: AccessibilityID.reminderRepeatCountDoneButton, in: app)
        app.expectReminderRepeatSystemNavigationBar()

        app.swipeBackFromLeftEdge()

        XCTAssertTrue(app.reminderRepeatScreen.waitForNonExistence(timeout: uiTimeout),
                      "Свайп від лівого краю не закрив екран «Повтори»")
        XCTAssertTrue(app.buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
                      "Після свайпу назад не видно головного вікна правила (немає «Зберегти») — закрився весь аркуш?")
        XCTAssertTrue(waitForRepeatSettingsValue("5 разів кожні 10 хв", in: app),
                      "Після свайпу назад рядок «Налаштувати повтори»: «\(app.reminderRepeatSettingsRow.plainLabelAndValue)»")
    }

    // MARK: - Збереження й скасування

    /// Наявне правило (за замовчуванням) → екран «Повтори»: кількість 5, інтервал 15 → «‹ Нагадування» →
    /// рядок «Налаштувати повтори» — «5 разів кожні 15 хв» → «Зберегти» → рядок правила «… · 5 разів кожні
    /// 15 хв» → знову вікно правила й екран «Повтори» — 5 і 15.
    @MainActor
    func testRepeatChangesSurviveBackAndSave() throws {
        let app = launchOnSwitchScreen()
        addDefaultReminder(in: app)

        openReminderRow(in: app)
        app.openReminderRepeatSettings()
        replaceText(in: countField(in: app), named: "поля кількості", with: "5", done: AccessibilityID.reminderRepeatCountDoneButton, in: app)
        replaceText(in: intervalField(in: app), named: "поля «Кожні»", with: "15", done: AccessibilityID.reminderRepeatIntervalDoneButton, in: app)
        app.closeReminderRepeatSettings()
        XCTAssertTrue(waitForRepeatSettingsValue("5 разів кожні 15 хв", in: app),
                      "Після «‹ Нагадування» зміни загубилися: «\(app.reminderRepeatSettingsRow.plainLabelAndValue)»")
        saveEditor(in: app)

        XCTAssertTrue(waitForRows(["Через 30 хв, коли увімкнено · 5 разів кожні 15 хв"], in: app), "Рядки: \(rowLabels(in: app))")

        openReminderRow(in: app)
        app.openReminderRepeatSettings()
        XCTAssertTrue(waitForValue("5", of: countField(in: app)), "Кількість після збереження: «\(countField(in: app).value ?? "nil")»")
        XCTAssertTrue(waitForValue("15", of: intervalField(in: app)), "Інтервал після збереження: «\(intervalField(in: app).value ?? "nil")»")
    }

    /// Наявне правило (за замовчуванням) → екран «Повтори»: «Поки не перемкну», «год» → «‹ Нагадування» →
    /// «Скасувати» → панель «Зміни в нагадуванні не збережуться.» → «Не зберігати» → рядок правила не змінився → знову
    /// вікно правила й екран «Повтори» — кількість, 2, 10, «хв».
    @MainActor
    func testRepeatChangesDiscardedByCancel() throws {
        let app = launchOnSwitchScreen()
        addDefaultReminder(in: app)

        openReminderRow(in: app)
        app.openReminderRepeatSettings()
        let untilToggled = countOption("untilToggled", in: app)
        app.revealInReminderSheet(untilToggled)
        select(untilToggled, what: "«Поки не перемкну»")
        let hours = intervalUnitOption("hours", in: app)
        app.revealInReminderSheet(hours)
        select(hours, what: "«год» в «Кожні»")
        app.closeReminderRepeatSettings()
        XCTAssertTrue(waitForRepeatSettingsValue("кожні 10 год, поки не перемкну", in: app),
                      "Рядок «Налаштувати повтори»: «\(app.reminderRepeatSettingsRow.plainLabelAndValue)»")
        cancelEditor(discarding: DiscardPanelText.editedRule, in: app)

        XCTAssertTrue(waitForRows([defaultRow], in: app), "Рядки: \(rowLabels(in: app))")
        XCTAssertTrue(
            stays(app.buttons[AccessibilityID.reminderRow].firstMatch, withoutBecoming: "label != '\(defaultRow)'", for: quietPeriod),
            "Рядок змінився після «Скасувати»"
        )

        openReminderRow(in: app)
        XCTAssertTrue(waitForRepeatSettingsValue("2 рази кожні 10 хв", in: app),
                      "Після «Скасувати» рядок «Налаштувати повтори»: «\(app.reminderRepeatSettingsRow.plainLabelAndValue)»")
        app.openReminderRepeatSettings()
        XCTAssertTrue(waitForSelected(countOption("count", in: app)), "Після «Скасувати» не вибрано варіант з кількістю")
        XCTAssertTrue(waitForValue("2", of: countField(in: app)), "Кількість після «Скасувати»: «\(countField(in: app).value ?? "nil")»")
        XCTAssertTrue(waitForValue("10", of: intervalField(in: app)), "Інтервал після «Скасувати»: «\(intervalField(in: app).value ?? "nil")»")
        XCTAssertTrue(waitForSelected(intervalUnitOption("minutes", in: app)), "Після «Скасувати» не вибрано «хв»")
    }

    // MARK: - Речення-підсумок наживо

    /// Головне вікно: речення за замовчуванням, приклад сповіщення «… · Увімкнено вже 30 хв» → «Через» порожнє —
    /// підказка «Вкажіть число від 1 до 120», рядка прикладу сповіщення немає → 45 → «через 45 хв», приклад
    /// «… · Увімкнено вже 45 хв» → «Завжди» → «після останнього перемикання» → екран «Повтори»: «Поки не перемкну» —
    /// речення там і після «‹ Нагадування» на головному вікні з «кожні 10 хв, поки не перемкнете» → вимкнути
    /// «Повторювати» → «Нагадаю один раз через 45 хв…» → «У певний час» → «Нагадаю о 09:00 щодня.» → зняти
    /// всі дні → «Виберіть хоча б один день».
    @MainActor
    func testSummaryFollowsAmountConditionRepeatsAndKind() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        let summary = app.anyElement(AccessibilityID.reminderSummary)
        XCTAssertTrue(summary.waitForExistence(timeout: uiTimeout), "Немає речення-підсумку на головному вікні")
        expectSummary("Нагадаю через 30 хв, якщо досі увімкнено, а далі ще 2 рази кожні 10 хв.", summary)
        XCTAssertLessThan(summary.frame.minY, app.buttons[AccessibilityID.reminderKindOption("afterDuration")].frame.minY,
                          "Речення-підсумок не над вибором типу")

        let preview = app.anyElement(AccessibilityID.reminderNotificationPreview)
        XCTAssertTrue(waitForNotificationPreview(switchName: switchName, body: "Увімкнено вже 30 хв", in: app),
                      "Рядок прикладу сповіщення: «\(notificationPreviewLabel(in: app))»")

        replaceText(in: amountField(in: app), named: "поля «Через»", with: "", done: AccessibilityID.reminderAmountDoneButton, in: app)
        expectSummary("Вкажіть число від 1 до 120", summary)
        XCTAssertTrue(preview.waitForNonExistence(timeout: uiTimeout),
                      "З порожнім «Через» лишився приклад сповіщення: «\(notificationPreviewLabel(in: app))»")
        replaceText(in: amountField(in: app), named: "поля «Через»", with: "45", done: AccessibilityID.reminderAmountDoneButton, in: app)
        expectSummary("Нагадаю через 45 хв, якщо досі увімкнено, а далі ще 2 рази кожні 10 хв.", summary)
        XCTAssertTrue(waitForNotificationPreview(switchName: switchName, body: "Увімкнено вже 45 хв", in: app),
                      "Після «Через» 45 приклад сповіщення: «\(notificationPreviewLabel(in: app))»")

        let always = app.buttons[AccessibilityID.reminderConditionOption("always")]
        app.revealInReminderSheet(always)
        select(always, what: "«Завжди»")
        expectSummary("Нагадаю через 45 хв після останнього перемикання, а далі ще 2 рази кожні 10 хв.", summary)

        app.openReminderRepeatSettings()
        let untilToggled = countOption("untilToggled", in: app)
        app.revealInReminderSheet(untilToggled)
        select(untilToggled, what: "«Поки не перемкну»")
        let untilToggledSentence = "Нагадаю через 45 хв після останнього перемикання, а далі кожні 10 хв, поки не перемкнете."
        expectSummary(untilToggledSentence, app.anyElement(AccessibilityID.reminderRepeatSummary), on: "екрані «Повтори»")
        app.closeReminderRepeatSettings()
        expectSummary(untilToggledSentence, summary)

        let toggle = app.switches[AccessibilityID.reminderRepeatToggle]
        app.revealInReminderSheet(toggle)
        flip(toggle)
        XCTAssertTrue(waitForValue("0", of: toggle), "Повтор не вимкнувся натисканням")
        expectSummary("Нагадаю один раз через 45 хв після останнього перемикання.", summary)

        let atTime = app.buttons[AccessibilityID.reminderKindOption("atTime")]
        app.revealInReminderSheet(atTime)
        select(atTime, what: "«У певний час»")
        expectSummary("Нагадаю о 09:00 щодня.", summary)

        for day in ["mon", "tue", "wed", "thu", "fri", "sat", "sun"] {
            let circle = app.buttons[AccessibilityID.reminderWeekday(day)]
            XCTAssertTrue(circle.waitForExistence(timeout: uiTimeout), "Немає кружечка дня \(day)")
            app.revealInReminderSheet(circle)
            circle.tap()
            XCTAssertTrue(waitForCondition { !circle.isSelected }, "День \(day) не знявся")
        }
        expectSummary("Виберіть хоча б один день", summary)
    }

    // MARK: - Перевірки

    /// Речення (без різниці між звичайними й нерозривними пробілами) стало `expected`.
    @MainActor
    private func expectSummary(_ expected: String, _ summary: XCUIElement, on place: String = "головному вікні",
                               file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(waitForPlainLabel(expected, of: summary),
                      "Речення на \(place): «\(label(of: summary))», очікувалося «\(expected)»", file: file, line: line)
    }

    @MainActor
    private func label(of element: XCUIElement) -> String {
        element.exists ? element.label : "немає елемента"
    }

    // MARK: - Кроки

    /// Запускає застосунок, додає перемикач «Газ горить» і відкриває його екран.
    @MainActor
    private func launchOnSwitchScreen() -> XCUIApplication {
        let app = XCUIApplication.launchedForTesting()
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        return app
    }

    @MainActor
    private func openNewReminderEditor(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let add = app.buttons[AccessibilityID.addReminderButton]
        XCTAssertTrue(add.waitForExistence(timeout: uiTimeout), "Немає кнопки «Додати нагадування»", file: file, line: line)
        revealOnSwitchScreen(add, in: app, file: file, line: line)
        add.tap()
        XCTAssertTrue(
            app.buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
            "Вікно правила не відкрилося", file: file, line: line
        )
    }

    /// Додає правило з типовими значеннями й чекає на його рядок.
    @MainActor
    private func addDefaultReminder(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        openNewReminderEditor(in: app, file: file, line: line)
        saveEditor(in: app, file: file, line: line)
        XCTAssertTrue(waitForRows([defaultRow], in: app), "Рядок нового правила не з'явився: \(rowLabels(in: app))", file: file, line: line)
    }

    @MainActor
    private func openReminderRow(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let row = app.buttons[AccessibilityID.reminderRow].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: uiTimeout), "Немає рядка правила", file: file, line: line)
        revealOnSwitchScreen(row, in: app, file: file, line: line)
        row.tap()
        XCTAssertTrue(
            app.buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
            "Натискання на рядок не відкрило вікно правила", file: file, line: line
        )
    }

    /// «Зберегти» вгорі аркуша: спершу аркуш прокручується до неї, якщо його гортали вниз.
    @MainActor
    private func saveEditor(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let save = app.buttons[AccessibilityID.reminderEditorSaveButton]
        app.revealInReminderSheet(save, file: file, line: line)
        XCTAssertTrue(save.isEnabled, "«Зберегти» недоступна", file: file, line: line)
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: uiTimeout), "Вікно правила не закрилося після «Зберегти»", file: file, line: line)
    }

    @MainActor
    private func cancelEditor(discarding message: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let cancel = app.buttons[AccessibilityID.reminderEditorCancelButton]
        XCTAssertTrue(cancel.waitForExistence(timeout: uiTimeout), "Немає «Скасувати» у вікні правила", file: file, line: line)
        app.revealInReminderSheet(cancel, file: file, line: line)
        cancel.tap()
        // Зі змінами «Скасувати» перепитує (рішення 2026-12-14).
        expectDiscardPanel(.reminder, message: message, in: app, file: file, line: line)
        app.discardButton(.reminder).tap()
        XCTAssertTrue(
            app.buttons[AccessibilityID.reminderEditorSaveButton].waitForNonExistence(timeout: uiTimeout),
            "Вікно правила не закрилося після «Скасувати»", file: file, line: line
        )
    }

    /// Стирає текст у полі й вводить `text` з екранної числової клавіатури; потім ховає клавіатуру
    /// кнопкою «Готово» `done` на панелі над нею.
    @MainActor
    private func replaceText(in field: XCUIElement, named name: String, with text: String, done: String,
                             in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Немає \(name)", file: file, line: line)
        app.revealInReminderSheet(field, file: file, line: line)
        // Біля правого краю: курсор стає в кінець тексту, тож `clearText()` стирає все.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: uiTimeout), "Клавіатура не відкрилася", file: file, line: line)
        field.clearText()
        if text.isEmpty {
            XCTAssertTrue(waitForEmptyValue(of: field), "Поле не спорожніло: «\(field.value ?? "nil")»", file: file, line: line)
        } else {
            field.typeText(text)
            XCTAssertTrue(waitForValue(text, of: field), "У полі «\(field.value ?? "nil")» замість «\(text)»", file: file, line: line)
        }
        let doneButton = app.buttons[done]
        XCTAssertTrue(doneButton.waitForExistence(timeout: uiTimeout), "Немає «Готово» над клавіатурою (\(done))", file: file, line: line)
        doneButton.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: uiTimeout), "Клавіатура не сховалася після «Готово»", file: file, line: line)
    }

    /// Обирає кнопку-варіант і чекає, поки вона стане вибраною.
    @MainActor
    private func select(_ option: XCUIElement, what: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(option.waitForExistence(timeout: uiTimeout), "Немає варіанта \(what)", file: file, line: line)
        option.tap()
        XCTAssertTrue(waitForSelected(option), "Натискання не обрало \(what)", file: file, line: line)
    }

    /// Перемикає `UISwitch`/`Toggle`: натискає по правому краю, де сам перемикач (не підпис).
    @MainActor
    private func flip(_ toggle: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(toggle.waitForExistence(timeout: uiTimeout), "Немає перемикача", file: file, line: line)
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
    }

    /// Прокручує екран перемикача, доки елемент не стане доступним для натискання.
    @MainActor
    private func revealOnSwitchScreen(_ element: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        for _ in 0..<5 where !element.isHittable {
            app.scrollSwitchScreenUpAboveKeyboard(file: file, line: line)
        }
        XCTAssertTrue(element.isHittable, "Елемент «\(element.label)» не видно навіть після прокрутки", file: file, line: line)
    }

    @MainActor
    private func amountField(in app: XCUIApplication) -> XCUIElement {
        app.textFields[AccessibilityID.reminderAmountField]
    }

    @MainActor
    private func countOption(_ option: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons[AccessibilityID.reminderRepeatCountOption(option)]
    }

    @MainActor
    private func countField(in app: XCUIApplication) -> XCUIElement {
        app.textFields[AccessibilityID.reminderRepeatCountField]
    }

    @MainActor
    private func intervalField(in app: XCUIApplication) -> XCUIElement {
        app.textFields[AccessibilityID.reminderRepeatIntervalField]
    }

    @MainActor
    private func intervalUnitOption(_ unit: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons[AccessibilityID.reminderRepeatIntervalUnitOption(unit)]
    }

    @MainActor
    private func rowLabels(in app: XCUIApplication) -> [String] {
        app.buttons.matching(identifier: AccessibilityID.reminderRow).allElementsBoundByIndex.map(\.label)
    }

    /// Чекає, поки рядки правил стануть саме такими (у порядку на екрані).
    @MainActor
    private func waitForRows(_ expected: [String], in app: XCUIApplication) -> Bool {
        waitForCondition { self.rowLabels(in: app) == expected }
    }
}
