import XCTest

/// Гнучкі повтори у вікні правила: коли «Повторювати» увімкнено (для обох типів) — у картці рядок
/// «Налаштувати повтори», що відкриває екран «Повтори» з «Скільки разів» (поле числа 1–30 або «Поки не
/// перемкну» з рядком про ліміт iOS) і «Кожні» (поле 1–120 і «хв» / «год»); коли вимкнено — рядка немає.
/// Рядок правила описує повтори.
/// Логіку (тексти, чернетка, план) перевіряють модульні тести `ReminderRepeat…Tests`; тут — те, що
/// потребує натискань і введення.
final class ReminderRepeatUITests: XCTestCase {
    /// Скільки чекати, щоб переконатися, що чогось НЕ сталося.
    private let quietPeriod: TimeInterval = 3
    private let switchName = "Газ горить"
    private let untilToggledNoteText = "iPhone тримає до 64 сповіщень наперед, тож повтори поповнюються, коли ви відкриваєте застосунок."
    private let intervalLimitNoteText = "Вкажіть число від 1 до 120"
    private let weekNoteText = "Повтори плануються на тиждень наперед. Якщо тиждень не відкривати застосунок, приходитиме лише перше нагадування."

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Блоки з'являються й зникають разом з «Повторювати»

    /// Нове правило «Через певний час» (повтор увімкнено за замовчуванням) → у картці рядок «Налаштувати
    /// повтори» зі значенням «2 рази кожні 10 хв», під перемикачем; полів повторів на головному вікні немає →
    /// екран «Повтори»: «Скільки разів» — вибрано кількість, у полі 2, рядка про ліміт немає; «Кожні»: 10, «хв»
    /// → назад → вимкнути «Повторювати» → рядка «Налаштувати повтори» немає → увімкнути → рядок знову, на
    /// екрані «Повтори» ті самі значення.
    @MainActor
    func testRepeatBlocksFollowRepeatToggle() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        let toggle = repeatToggle(in: app)
        XCTAssertTrue(waitForValue("1", of: toggle), "Передумова: для 30 хв повтор увімкнено")

        let row = app.reminderRepeatSettingsRow
        XCTAssertTrue(row.waitForExistence(timeout: uiTimeout), "З увімкненим повтором немає рядка «Налаштувати повтори»")
        XCTAssertTrue(waitForRepeatSettingsValue("2 рази кожні 10 хв", in: app), "Рядок «Налаштувати повтори»: «\(row.plainLabelAndValue)»")
        XCTAssertGreaterThan(row.frame.minY, toggle.frame.minY, "Рядок «Налаштувати повтори» не під перемикачем «Повторювати»")
        expectNoRepeatBlocks(in: app, what: "На головному вікні")

        app.openReminderRepeatSettings()
        expectRepeatBlocksWithDefaults(in: app)
        XCTAssertFalse(untilToggledNote(in: app).exists, "Рядок про ліміт показано, хоча «Поки не перемкну» не вибрано")
        XCTAssertFalse(toggle.exists && toggle.isHittable, "На екрані «Повтори» є свій перемикач «Повторювати»")
        app.closeReminderRepeatSettings()

        reveal(toggle, in: app)
        flip(toggle)
        XCTAssertTrue(waitForValue("0", of: toggle), "Повтор не вимкнувся натисканням")
        XCTAssertTrue(row.waitForNonExistence(timeout: uiTimeout), "Без повтору лишився рядок «Налаштувати повтори»")
        expectNoRepeatBlocks(in: app, what: "Без повтору")

        flip(toggle)
        XCTAssertTrue(waitForValue("1", of: toggle), "Повтор не увімкнувся натисканням")
        XCTAssertTrue(row.waitForExistence(timeout: uiTimeout), "Після увімкнення повтору немає рядка «Налаштувати повтори»")
        XCTAssertTrue(waitForRepeatSettingsValue("2 рази кожні 10 хв", in: app), "Рядок «Налаштувати повтори»: «\(row.plainLabelAndValue)»")
        app.openReminderRepeatSettings()
        expectRepeatBlocksWithDefaults(in: app)
    }

    /// «У певний час» (повтор вимкнено) → рядка «Налаштувати повтори» й полів повторів немає → увімкнути
    /// «Повторювати» → екран «Повтори»: поля є разом з приміткою про тиждень → «Поки не перемкну» → є і рядок
    /// про ліміт, і примітка про тиждень → назад → «Зберегти» → рядок «О 09:00 щодня, коли увімкнено · кожні
    /// 10 хв, поки не перемкну».
    @MainActor
    func testAtTimeRuleGetsRepeatBlocksWhenRepeatTurnedOn() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        select(kindOption("atTime", in: app), what: "«У певний час»")
        let toggle = repeatToggle(in: app)
        XCTAssertTrue(waitForValue("0", of: toggle), "Для «У певний час» повтор не вимкнено за замовчуванням")
        XCTAssertTrue(
            stays(app.reminderRepeatSettingsRow, withoutBecoming: "exists == true", for: quietPeriod),
            "Рядок «Налаштувати повтори» показано, хоча «Повторювати» вимкнено"
        )
        expectNoRepeatBlocks(in: app, what: "Без повтору")

        reveal(toggle, in: app)
        flip(toggle)
        XCTAssertTrue(waitForValue("1", of: toggle), "Повтор не увімкнувся натисканням")
        app.openReminderRepeatSettings()
        expectRepeatBlocksWithDefaults(in: app)
        XCTAssertTrue(weekNote(in: app).waitForExistence(timeout: uiTimeout), "Немає примітки про тиждень")
        XCTAssertEqual(weekNote(in: app).label, weekNoteText)

        let untilToggled = countOption("untilToggled", in: app)
        reveal(untilToggled, in: app)
        select(untilToggled, what: "«Поки не перемкну»")
        XCTAssertTrue(untilToggledNote(in: app).waitForExistence(timeout: uiTimeout), "Немає рядка про ліміт під «Поки не перемкну»")
        XCTAssertTrue(weekNote(in: app).exists, "Примітка про тиждень зникла після вибору «Поки не перемкну»")
        app.closeReminderRepeatSettings()
        saveEditor(in: app)

        XCTAssertTrue(
            waitForRows(["О 09:00 щодня, коли увімкнено · кожні 10 хв, поки не перемкну"], in: app),
            "Рядки: \(rowLabels(in: app))"
        )
    }

    // MARK: - Кількість, інтервал, одиниця

    /// Перемикач увімкнено → нове правило → екран «Повтори»: кількість 5, інтервал 2, «год» → назад →
    /// рядок «Налаштувати повтори» — «5 разів кожні 2 год», приклад сповіщення не змінився → «Зберегти» →
    /// рядок «Через 30 хв, коли увімкнено · 5 разів кожні 2 год», заплановано перше нагадування й 5 повторів
    /// кожні 2 год → рядок → екран «Повтори» — ті самі значення.
    @MainActor
    func testChangingCountIntervalAndUnitUpdatesRowAndPlan() throws {
        let app = launchOnSwitchScreen()
        let switchToggle = app.switches[AccessibilityID.switchScreenToggle]
        flip(switchToggle)
        XCTAssertTrue(waitForValue("1", of: switchToggle), "Перемикач не увімкнувся")
        openNewReminderEditor(in: app)
        app.openReminderRepeatSettings()

        replaceText(in: countField(in: app), named: "поля кількості", with: "5", done: AccessibilityID.reminderRepeatCountDoneButton, in: app)
        replaceText(in: intervalField(in: app), named: "поля «Кожні»", with: "2", done: AccessibilityID.reminderRepeatIntervalDoneButton, in: app)
        let hours = intervalUnitOption("hours", in: app)
        reveal(hours, in: app)
        select(hours, what: "«год» в «Кожні»")
        XCTAssertFalse(intervalUnitOption("minutes", in: app).isSelected, "Після вибору «год» лишилося вибраним «хв»")
        app.closeReminderRepeatSettings()

        XCTAssertTrue(waitForRepeatSettingsValue("5 разів кожні 2 год", in: app),
                      "Рядок «Налаштувати повтори»: «\(app.reminderRepeatSettingsRow.plainLabelAndValue)»")
        XCTAssertTrue(
            waitForNotificationPreview(switchName: switchName, body: "Увімкнено вже 30 хв", in: app),
            "Приклад сповіщення змінився від повторів: «\(notificationPreviewLabel(in: app))»"
        )
        saveEditor(in: app)

        XCTAssertTrue(waitForRows(["Через 30 хв, коли увімкнено · 5 разів кожні 2 год"], in: app), "Рядки: \(rowLabels(in: app))")

        let plan = ["30 хв", "2 год 30 хв", "4 год 30 хв", "6 год 30 хв", "8 год 30 хв", "10 год 30 хв"]
            .map { "Увімкнено вже \($0)" }.joined(separator: "\n")
        XCTAssertTrue(waitForProbe(plan, in: app), "Заплановано: «\(probeValue(in: app))»")

        openReminderRow(in: app)
        app.openReminderRepeatSettings()
        XCTAssertTrue(waitForValue("5", of: countField(in: app)), "Кількість у вікні правила: «\(countField(in: app).value ?? "nil")»")
        XCTAssertTrue(waitForSelected(countOption("count", in: app)), "У вікні правила не вибрано варіант з кількістю")
        XCTAssertTrue(waitForValue("2", of: intervalField(in: app)), "Інтервал у вікні правила: «\(intervalField(in: app).value ?? "nil")»")
        XCTAssertTrue(waitForSelected(intervalUnitOption("hours", in: app)), "У вікні правила не вибрано «год»")
    }

    // MARK: - «Поки не перемкну»

    /// Екран «Повтори»: «Поки не перемкну» → під ним рядок про ліміт (дослівно) → назад до кількості →
    /// рядка немає → знову «Поки не перемкну» → назад → рядок «Налаштувати повтори» — «кожні 10 хв, поки не
    /// перемкну» → «Зберегти» → рядок «… · кожні 10 хв, поки не перемкну» → у вікні правила на екрані
    /// «Повтори» вибрано «Поки не перемкну», рядок про ліміт є.
    @MainActor
    func testUntilToggledShowsNoteAndRow() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        app.openReminderRepeatSettings()
        let untilToggled = countOption("untilToggled", in: app)
        XCTAssertTrue(untilToggled.waitForExistence(timeout: uiTimeout), "Немає варіанта «Поки не перемкну»")
        XCTAssertEqual(untilToggled.label, "Поки не перемкну")
        XCTAssertFalse(untilToggled.isSelected, "«Поки не перемкну» вибрано за замовчуванням")

        reveal(untilToggled, in: app)
        select(untilToggled, what: "«Поки не перемкну»")
        XCTAssertFalse(countOption("count", in: app).isSelected, "Після «Поки не перемкну» лишився вибраним варіант з кількістю")
        let note = untilToggledNote(in: app)
        XCTAssertTrue(note.waitForExistence(timeout: uiTimeout), "Немає рядка про ліміт під «Поки не перемкну»")
        XCTAssertEqual(note.label, untilToggledNoteText)
        XCTAssertGreaterThan(note.frame.minY, untilToggled.frame.minY, "Рядок про ліміт не під «Поки не перемкну»")

        let count = countOption("count", in: app)
        reveal(count, in: app)
        select(count, what: "варіант з кількістю")
        XCTAssertTrue(untilToggledNote(in: app).waitForNonExistence(timeout: uiTimeout), "Рядок про ліміт лишився після вибору кількості")

        select(untilToggled, what: "«Поки не перемкну»")
        XCTAssertTrue(untilToggledNote(in: app).waitForExistence(timeout: uiTimeout), "Рядок про ліміт не з'явився вдруге")
        app.closeReminderRepeatSettings()
        XCTAssertTrue(waitForRepeatSettingsValue("кожні 10 хв, поки не перемкну", in: app),
                      "Рядок «Налаштувати повтори»: «\(app.reminderRepeatSettingsRow.plainLabelAndValue)»")
        saveEditor(in: app)

        XCTAssertTrue(
            waitForRows(["Через 30 хв, коли увімкнено · кожні 10 хв, поки не перемкну"], in: app),
            "Рядки: \(rowLabels(in: app))"
        )

        openReminderRow(in: app)
        app.openReminderRepeatSettings()
        let reopened = countOption("untilToggled", in: app)
        XCTAssertTrue(reopened.waitForExistence(timeout: uiTimeout), "У вікні правила немає «Поки не перемкну»")
        XCTAssertTrue(waitForSelected(reopened), "У вікні правила не вибрано «Поки не перемкну»")
        XCTAssertTrue(untilToggledNote(in: app).waitForExistence(timeout: uiTimeout), "У вікні правила немає рядка про ліміт")
    }

    // MARK: - Невалідна кількість

    /// Екран «Повтори»: порожня кількість → назад → «Зберегти» неактивна, рядок «Налаштувати повтори» —
    /// «Перевірте числа» → «Поки не перемкну» (кількість не важить) → назад → активна → знову кількість →
    /// назад → неактивна → вимкнути «Повторювати» → активна.
    @MainActor
    func testEmptyRepeatCountDisablesSaveOnlyWhenItMatters() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        let save = app.buttons[AccessibilityID.reminderEditorSaveButton]

        app.openReminderRepeatSettings()
        replaceText(in: countField(in: app), named: "поля кількості", with: "", done: AccessibilityID.reminderRepeatCountDoneButton, in: app)
        app.closeReminderRepeatSettings()
        XCTAssertTrue(waitForEnabled(false, save), "З порожньою кількістю «Зберегти» активна")
        XCTAssertTrue(waitForRepeatSettingsValue("Перевірте числа", in: app),
                      "Рядок «Налаштувати повтори» з порожньою кількістю: «\(app.reminderRepeatSettingsRow.plainLabelAndValue)»")

        app.openReminderRepeatSettings()
        let untilToggled = countOption("untilToggled", in: app)
        reveal(untilToggled, in: app)
        select(untilToggled, what: "«Поки не перемкну»")
        app.closeReminderRepeatSettings()
        XCTAssertTrue(waitForEnabled(true, save), "З «Поки не перемкну» «Зберегти» неактивна через порожню кількість")

        app.openReminderRepeatSettings()
        let count = countOption("count", in: app)
        reveal(count, in: app)
        select(count, what: "варіант з кількістю")
        app.closeReminderRepeatSettings()
        XCTAssertTrue(waitForEnabled(false, save), "Після повернення до порожньої кількості «Зберегти» активна")

        let toggle = repeatToggle(in: app)
        reveal(toggle, in: app)
        flip(toggle)
        XCTAssertTrue(waitForValue("0", of: toggle), "Повтор не вимкнувся натисканням")
        XCTAssertTrue(waitForEnabled(true, save), "Без повтору «Зберегти» неактивна через порожню кількість")
    }

    // MARK: - Межа інтервалу

    /// Екран «Повтори», «Кожні»: 121 → під полем «Вкажіть число від 1 до 120», пояснення «Повтори прийдуть…»
    /// немає (некоректні числа підказує лише текст під полем) → назад → «Зберегти» неактивна → знову «Повтори»,
    /// 120 → підказки немає, пояснення є («через 120 і 240 хв…») → назад → «Зберегти» активна.
    @MainActor
    func testIntervalAbove120ShowsNoteAndDisablesSave() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        let save = app.buttons[AccessibilityID.reminderEditorSaveButton]
        let note = app.staticTexts[intervalLimitNoteText]
        let explanation = app.anyElement(AccessibilityID.reminderRepeatExplanation)

        app.openReminderRepeatSettings()
        XCTAssertTrue(explanation.waitForExistence(timeout: uiTimeout), "З типовими повторами немає пояснення внизу екрана «Повтори»")
        replaceText(in: intervalField(in: app), named: "поля «Кожні»", with: "121", done: AccessibilityID.reminderRepeatIntervalDoneButton, in: app)
        XCTAssertTrue(note.waitForExistence(timeout: uiTimeout), "Під «Кожні» з 121 немає «\(intervalLimitNoteText)»")
        XCTAssertGreaterThan(note.frame.minY, intervalField(in: app).frame.minY, "Підказка не під полем «Кожні»")
        XCTAssertTrue(explanation.waitForNonExistence(timeout: uiTimeout),
                      "З інтервалом 121 лишилося пояснення: «\(explanation.exists ? explanation.label : "")»")
        app.closeReminderRepeatSettings()
        XCTAssertTrue(waitForEnabled(false, save), "З інтервалом 121 «Зберегти» активна")

        app.openReminderRepeatSettings()
        replaceText(in: intervalField(in: app), named: "поля «Кожні»", with: "120", done: AccessibilityID.reminderRepeatIntervalDoneButton, in: app)
        XCTAssertTrue(note.waitForNonExistence(timeout: uiTimeout), "З інтервалом 120 лишилася підказка «\(intervalLimitNoteText)»")
        XCTAssertTrue(
            waitForPlainLabel("Повтори прийдуть через 120 і 240 хв після першого нагадування. Перемикання зупиняє їх.", of: explanation),
            "З інтервалом 120 пояснення: «\(explanation.exists ? explanation.label : "немає елемента")»"
        )
        app.closeReminderRepeatSettings()
        XCTAssertTrue(waitForEnabled(true, save), "З інтервалом 120 «Зберегти» неактивна")
    }

    // MARK: - Перевірки

    /// Блоки повторів є, зі значеннями за замовчуванням: вибрано кількість, 2, кожні 10 хв.
    @MainActor
    private func expectRepeatBlocksWithDefaults(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let count = countOption("count", in: app)
        let untilToggled = countOption("untilToggled", in: app)
        XCTAssertTrue(count.waitForExistence(timeout: uiTimeout), "Немає блоку «Скільки разів» (варіант з кількістю)", file: file, line: line)
        XCTAssertTrue(untilToggled.exists, "Немає варіанта «Поки не перемкну»", file: file, line: line)
        XCTAssertTrue(waitForSelected(count), "За замовчуванням не вибрано варіант з кількістю", file: file, line: line)
        XCTAssertFalse(untilToggled.isSelected, "«Поки не перемкну» вибрано за замовчуванням", file: file, line: line)
        XCTAssertTrue(countField(in: app).waitForExistence(timeout: uiTimeout), "Немає поля кількості", file: file, line: line)
        XCTAssertTrue(waitForValue("2", of: countField(in: app)), "Кількість за замовчуванням не 2: «\(countField(in: app).value ?? "nil")»", file: file, line: line)
        XCTAssertTrue(intervalField(in: app).waitForExistence(timeout: uiTimeout), "Немає поля «Кожні»", file: file, line: line)
        XCTAssertTrue(waitForValue("10", of: intervalField(in: app)), "Інтервал за замовчуванням не 10: «\(intervalField(in: app).value ?? "nil")»", file: file, line: line)
        XCTAssertTrue(waitForSelected(intervalUnitOption("minutes", in: app)), "За замовчуванням не вибрано «хв»", file: file, line: line)
        XCTAssertFalse(intervalUnitOption("hours", in: app).isSelected, "«год» вибрано за замовчуванням", file: file, line: line)
    }

    /// Полів повторів немає (`what` — де саме: «На головному вікні», «Без повтору»).
    @MainActor
    private func expectNoRepeatBlocks(in app: XCUIApplication, what: String, file: StaticString = #filePath, line: UInt = #line) {
        let elements: [(XCUIElement, String)] = [
            (countOption("count", in: app), "варіант з кількістю"),
            (countOption("untilToggled", in: app), "«Поки не перемкну»"),
            (countField(in: app), "поле кількості"),
            (untilToggledNote(in: app), "рядок про ліміт"),
            (intervalField(in: app), "поле «Кожні»"),
            (intervalUnitOption("minutes", in: app), "«хв» в «Кожні»"),
            (intervalUnitOption("hours", in: app), "«год» в «Кожні»")
        ]
        for (element, name) in elements {
            XCTAssertTrue(element.waitForNonExistence(timeout: uiTimeout), "\(what) є: \(name)", file: file, line: line)
        }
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
        reveal(save, in: app, file: file, line: line)
        XCTAssertTrue(save.isEnabled, "«Зберегти» недоступна", file: file, line: line)
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: uiTimeout), "Вікно правила не закрилося після «Зберегти»", file: file, line: line)
    }

    /// Стирає текст у полі й вводить `text` з екранної числової клавіатури; потім ховає клавіатуру
    /// кнопкою «Готово» `done` на панелі над нею.
    @MainActor
    private func replaceText(in field: XCUIElement, named name: String, with text: String, done: String,
                             in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Немає \(name)", file: file, line: line)
        reveal(field, in: app, file: file, line: line)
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

    /// Прокручує вікно правила до елемента (вгору чи вниз). Жест — по правому полю аркуша, поза
    /// кнопками й полями, щоб нічого не натиснути. Клавіатуру тести ховають перед прокручуванням.
    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let window = app.windows.element(boundBy: 0)
        for _ in 0..<6 where !element.isHittable {
            let frame = window.frame
            let x = frame.maxX - 6
            let upper = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: frame.height * 0.35))
            let lower = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: frame.height * 0.7))
            if element.frame.midY < frame.midY {
                upper.press(forDuration: 0.05, thenDragTo: lower, withVelocity: .default, thenHoldForDuration: 0.05)
            } else {
                lower.press(forDuration: 0.05, thenDragTo: upper, withVelocity: .default, thenHoldForDuration: 0.05)
            }
        }
        XCTAssertTrue(element.isHittable, "Елемент не видно навіть після прокрутки вікна правила", file: file, line: line)
    }

    @MainActor
    private func kindOption(_ kind: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons[AccessibilityID.reminderKindOption(kind)]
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
    private func untilToggledNote(in app: XCUIApplication) -> XCUIElement {
        element(AccessibilityID.reminderRepeatUntilToggledNote, in: app)
    }

    @MainActor
    private func weekNote(in app: XCUIApplication) -> XCUIElement {
        element(AccessibilityID.reminderRepeatWeekNote, in: app)
    }

    @MainActor
    private func repeatToggle(in app: XCUIApplication) -> XCUIElement {
        app.switches[AccessibilityID.reminderRepeatToggle]
    }

    @MainActor
    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @MainActor
    private func waitForEnabled(_ enabled: Bool, _ element: XCUIElement) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == %@", NSNumber(value: enabled)), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: uiTimeout) == .completed
    }

    @MainActor
    private func rowLabels(in app: XCUIApplication) -> [String] {
        app.buttons.matching(identifier: AccessibilityID.reminderRow).allElementsBoundByIndex.map(\.label)
    }

    /// Чекає, поки рядки правил стануть саме такими (у порядку на екрані).
    @MainActor
    private func waitForRows(_ expected: [String], in app: XCUIApplication) -> Bool {
        let deadline = Date.now.addingTimeInterval(uiTimeout)
        repeat {
            if rowLabels(in: app) == expected { return true }
            _ = app.buttons[AccessibilityID.reminderRow].waitForExistence(timeout: 0.5)
        } while Date.now < deadline
        return rowLabels(in: app) == expected
    }

    // MARK: - Заплановані сповіщення (центр у пам'яті)

    @MainActor
    private func probeValue(in app: XCUIApplication) -> String {
        (element(AccessibilityID.pendingRemindersProbe, in: app).value as? String) ?? "nil"
    }

    @MainActor
    private func waitForProbe(_ expected: String, in app: XCUIApplication) -> Bool {
        let probe = element(AccessibilityID.pendingRemindersProbe, in: app)
        XCTAssertTrue(probe.waitForExistence(timeout: uiTimeout), "Немає елемента pendingRemindersProbe (тестовий режим)")
        return waitForValue(expected, of: probe)
    }
}
