import XCTest

/// Вікно правила з вибором типу (етап 2б): «Через певний час» / «У певний час». Для «у певний час» —
/// коліщатко часу «О» (24 год), сім кружечків днів «Пн … Нд», «Повторювати» (за замовчуванням вимкнено);
/// коли повтор увімкнено — примітка про повтори на тиждень наперед на екрані «Повтори» (не на головному вікні).
/// Логіку чернетки (значення за замовчуванням, зміна типу, «Зберегти») перевіряють модульні тести
/// `ReminderAtTimeEditorTests`; тут — лише те, що потребує натискань.
final class ReminderAtTimeUITests: XCTestCase {
    /// Скільки чекати, щоб переконатися, що чогось НЕ сталося.
    private let quietPeriod: TimeInterval = 3
    private let switchName = "Газ горить"
    private let weekNoteText = "Повтори плануються на тиждень наперед. Якщо тиждень не відкривати застосунок, приходитиме лише перше нагадування."
    /// Дні з понеділка — у такому порядку кружечки на екрані.
    private let weekdays = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Вибір типу

    /// Нове правило відкривається з «Через певний час» (є поле числа, немає коліщатка й днів) →
    /// «У певний час» → коліщатко годин і хвилин (два барабани, 24 год), сім кружечків Пн…Нд, усі вибрані,
    /// поля числа немає, «Повторювати» вимкнено без примітки й без рядка «Налаштувати повтори», приклад
    /// «Сповіщення: … · Досі увімкнено» → «Зберегти» → рядок «О 09:00 щодня, коли увімкнено».
    @MainActor
    func testAtTimeKindShowsItsFieldsWithDefaults() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)

        let afterDuration = kindOption("afterDuration", in: app)
        let atTime = kindOption("atTime", in: app)
        XCTAssertTrue(afterDuration.waitForExistence(timeout: uiTimeout), "Немає вибору типу «Через певний час»")
        XCTAssertTrue(atTime.exists, "Немає вибору типу «У певний час»")
        XCTAssertEqual(afterDuration.label, "Через певний час")
        XCTAssertEqual(atTime.label, "У певний час")
        XCTAssertTrue(waitForSelected(afterDuration), "Нове правило відкрилося не з «Через певний час»")
        XCTAssertFalse(atTime.isSelected, "«У певний час» обрано за замовчуванням")
        XCTAssertTrue(amountField(in: app).exists, "Для «Через певний час» немає поля числа")
        XCTAssertFalse(timePicker(in: app).exists, "Для «Через певний час» показано коліщатко часу")
        XCTAssertFalse(weekday("mon", in: app).exists, "Для «Через певний час» показано дні")

        select(atTime, what: "«У певний час»")
        XCTAssertFalse(afterDuration.isSelected, "Після вибору «У певний час» лишилося обраним «Через певний час»")
        let picker = timePicker(in: app)
        XCTAssertTrue(picker.waitForExistence(timeout: uiTimeout), "Немає коліщатка часу «О»")
        XCTAssertEqual(picker.pickerWheels.count, 2, "Коліщатко часу не з двох барабанів (години, хвилини) — є AM/PM?")
        XCTAssertTrue(amountField(in: app).waitForNonExistence(timeout: uiTimeout), "Для «У певний час» лишилося поле числа")
        for day in weekdays {
            let circle = weekday(day, in: app)
            XCTAssertTrue(circle.waitForExistence(timeout: uiTimeout), "Немає кружечка дня \(day)")
            XCTAssertTrue(circle.isSelected, "День \(day) не вибрано за замовчуванням")
        }
        XCTAssertEqual(dayOrderOnScreen(in: app), weekdays, "Дні не по порядку з понеділка")
        XCTAssertTrue(waitForValue("0", of: repeatToggle(in: app)), "Для «У певний час» повтор не вимкнено за замовчуванням")
        XCTAssertFalse(weekNote(in: app).exists, "Примітку про повтори показано, хоча «Повторювати» вимкнено")
        XCTAssertFalse(app.reminderRepeatSettingsRow.exists, "Рядок «Налаштувати повтори» показано, хоча «Повторювати» вимкнено")
        XCTAssertTrue(
            waitForNotificationPreview(switchName: switchName, body: "Досі увімкнено", in: app),
            "Приклад сповіщення: «\(notificationPreviewLabel(in: app))»"
        )

        saveEditor(in: app)

        XCTAssertTrue(waitForRows(["О 09:00 щодня, коли увімкнено"], in: app), "Рядки: \(rowLabels(in: app))")
    }

    /// Примітка про повтори — лише на екрані «Повтори» і лише для «у певний час»: для «Через певний час»
    /// її немає й з увімкненим повтором (ні на головному вікні, ні на екрані «Повтори»); для «у певний час»
    /// поки «Повторювати» вимкнено — немає ні примітки, ні рядка «Налаштувати повтори»; після увімкнення на
    /// головному вікні примітки немає, а на екрані «Повтори» вона є (дослівний текст, під полем «Кожні») →
    /// вимкнути → немає → увімкнути знову → на екрані «Повтори» знову є → «Через певний час» → на екрані
    /// «Повтори» її немає.
    @MainActor
    func testRepeatWeekNoteFollowsRepeatToggle() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        XCTAssertTrue(waitForValue("1", of: repeatToggle(in: app)), "Передумова: для 30 хв повтор увімкнено")
        XCTAssertFalse(weekNote(in: app).exists, "Для «Через певний час» показано примітку про повтори")
        app.openReminderRepeatSettings()
        XCTAssertTrue(stays(weekNote(in: app), withoutBecoming: "exists == true", for: quietPeriod),
                      "Для «Через певний час» на екрані «Повтори» показано примітку про тиждень")
        app.closeReminderRepeatSettings()

        let atTime = kindOption("atTime", in: app)
        reveal(atTime, in: app)
        select(atTime, what: "«У певний час»")
        let toggle = repeatToggle(in: app)
        XCTAssertTrue(waitForValue("0", of: toggle), "Після вибору «У певний час» повтор не вимкнувся")
        XCTAssertTrue(stays(weekNote(in: app), withoutBecoming: "exists == true", for: quietPeriod),
                      "Примітку показано, хоча «Повторювати» вимкнено")
        XCTAssertFalse(app.reminderRepeatSettingsRow.exists, "Рядок «Налаштувати повтори» показано, хоча «Повторювати» вимкнено")

        reveal(toggle, in: app)
        flip(toggle)
        XCTAssertTrue(waitForValue("1", of: toggle), "Повтор не увімкнувся натисканням")
        XCTAssertTrue(stays(weekNote(in: app), withoutBecoming: "exists == true", for: quietPeriod),
                      "Примітка про тиждень лишилася на головному вікні — має бути на екрані «Повтори»")
        app.openReminderRepeatSettings()
        let note = weekNote(in: app)
        XCTAssertTrue(note.waitForExistence(timeout: uiTimeout), "Після увімкнення повтору на екрані «Повтори» немає примітки")
        XCTAssertEqual(note.label, weekNoteText)
        XCTAssertTrue(app.reminderRepeatScreen.exists, "Примітка є, але екрана «Повтори» не видно")
        let intervalField = app.textFields[AccessibilityID.reminderRepeatIntervalField]
        XCTAssertTrue(intervalField.waitForExistence(timeout: uiTimeout), "На екрані «Повтори» немає поля «Кожні»")
        XCTAssertGreaterThan(note.frame.minY, intervalField.frame.maxY,
                             "Примітка про тиждень не під полем «Кожні» на екрані «Повтори»: примітка \(note.frame), поле \(intervalField.frame)")
        app.closeReminderRepeatSettings()

        reveal(toggle, in: app)
        flip(toggle)
        XCTAssertTrue(waitForValue("0", of: toggle), "Повтор не вимкнувся натисканням")
        XCTAssertTrue(app.reminderRepeatSettingsRow.waitForNonExistence(timeout: uiTimeout), "Після вимкнення повтору лишився рядок «Налаштувати повтори»")
        XCTAssertFalse(weekNote(in: app).exists, "Після вимкнення повтору примітка лишилася")

        flip(toggle)
        XCTAssertTrue(waitForValue("1", of: toggle), "Повтор не увімкнувся вдруге")
        app.openReminderRepeatSettings()
        XCTAssertTrue(weekNote(in: app).waitForExistence(timeout: uiTimeout), "Після повторного увімкнення на екрані «Повтори» немає примітки")
        app.closeReminderRepeatSettings()

        let afterDuration = kindOption("afterDuration", in: app)
        reveal(afterDuration, in: app)
        select(afterDuration, what: "«Через певний час»")
        XCTAssertTrue(waitForValue("1", of: repeatToggle(in: app)), "Передумова: для 30 хв повтор увімкнено")
        XCTAssertTrue(weekNote(in: app).waitForNonExistence(timeout: uiTimeout), "Для «Через певний час» лишилася примітка")
        app.openReminderRepeatSettings()
        XCTAssertTrue(stays(weekNote(in: app), withoutBecoming: "exists == true", for: quietPeriod),
                      "Для «Через певний час» на екрані «Повтори» лишилася примітка про тиждень")
    }

    /// Приклад сповіщення для «у певний час» — за поточним станом перемикача: перемикач увімкнено,
    /// «Завжди» → «Сповіщення: … · Зараз увімкнено»; «Коли вимкнено» → «… · Досі вимкнено».
    @MainActor
    func testAtTimePreviewFollowsSwitchState() throws {
        let app = launchOnSwitchScreen()
        flip(app.switches[AccessibilityID.switchScreenToggle])
        XCTAssertTrue(waitForValue("1", of: app.switches[AccessibilityID.switchScreenToggle]), "Перемикач не увімкнувся")
        openNewReminderEditor(in: app)
        select(kindOption("atTime", in: app), what: "«У певний час»")

        select(conditionOption("always", in: app), what: "«Завжди»")
        XCTAssertTrue(waitForNotificationPreview(switchName: switchName, body: "Зараз увімкнено", in: app),
                      "Приклад для «Завжди» на увімкненому: «\(notificationPreviewLabel(in: app))»")

        select(conditionOption("off", in: app), what: "«Коли вимкнено»")
        XCTAssertTrue(waitForNotificationPreview(switchName: switchName, body: "Досі вимкнено", in: app),
                      "Приклад для «Коли вимкнено»: «\(notificationPreviewLabel(in: app))»")
    }

    // MARK: - Збереження

    /// Перемикач увімкнено → нове правило «У певний час» → на коліщатку 22:30 → зняти вт, чт, сб, нд →
    /// «Зберегти» → рядок «О 22:30 у пн, ср, пт, коли увімкнено», заплановано сповіщення «Досі увімкнено».
    @MainActor
    func testSavingAtTimeRuleShowsRowAndPlansReminder() throws {
        let app = launchOnSwitchScreen()
        let toggle = app.switches[AccessibilityID.switchScreenToggle]
        flip(toggle)
        XCTAssertTrue(waitForValue("1", of: toggle), "Перемикач не увімкнувся")

        openNewReminderEditor(in: app)
        select(kindOption("atTime", in: app), what: "«У певний час»")
        setTime(hour: "22", minute: "30", in: app)
        for day in ["tue", "thu", "sat", "sun"] {
            toggleDay(day, expectSelected: false, in: app)
        }
        for day in ["mon", "wed", "fri"] {
            XCTAssertTrue(weekday(day, in: app).isSelected, "День \(day) перестав бути вибраним")
        }
        saveEditor(in: app)

        XCTAssertTrue(waitForRows(["О 22:30 у пн, ср, пт, коли увімкнено"], in: app), "Рядки: \(rowLabels(in: app))")
        XCTAssertTrue(
            waitForProbeOnly("Досі увімкнено", in: app),
            "Не заплановано сповіщень «Досі увімкнено» (або є інші): «\(probeValue(in: app))»"
        )
    }

    /// «У певний час» → зняти всі сім днів → «Зберегти» неактивна; вибрати середу → знову активна.
    @MainActor
    func testNoDaysDisablesSave() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        select(kindOption("atTime", in: app), what: "«У певний час»")
        let save = app.buttons[AccessibilityID.reminderEditorSaveButton]

        for day in weekdays {
            XCTAssertTrue(save.isEnabled, "«Зберегти» неактивна, хоча ще не всі дні знято (перед \(day))")
            toggleDay(day, expectSelected: false, in: app)
        }
        XCTAssertTrue(waitForEnabled(false, save), "Без жодного дня «Зберегти» активна")

        toggleDay("wed", expectSelected: true, in: app)
        XCTAssertTrue(waitForEnabled(true, save), "З вибраною середою «Зберегти» неактивна")
    }

    // MARK: - Наявне правило

    /// Збережене правило «О 22:30 у пн, ср, пт» → рядок → вікно з «У певний час», 22:30 на коліщатку,
    /// вибрані пн, ср, пт → «Через певний час» → є поле числа, немає коліщатка → «Зберегти» →
    /// єдиний рядок «Через …».
    @MainActor
    func testEditingAtTimeRuleShowsItsValuesAndChangesKind() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        select(kindOption("atTime", in: app), what: "«У певний час»")
        setTime(hour: "22", minute: "30", in: app)
        for day in ["tue", "thu", "sat", "sun"] {
            toggleDay(day, expectSelected: false, in: app)
        }
        saveEditor(in: app)
        XCTAssertTrue(waitForRows(["О 22:30 у пн, ср, пт, коли увімкнено"], in: app), "Рядки: \(rowLabels(in: app))")

        openReminderRow(in: app)
        XCTAssertTrue(waitForSelected(kindOption("atTime", in: app)), "Вікно наявного правила не з «У певний час»")
        XCTAssertFalse(kindOption("afterDuration", in: app).isSelected, "Обрано «Через певний час»")
        let picker = timePicker(in: app)
        XCTAssertTrue(picker.waitForExistence(timeout: uiTimeout), "Немає коліщатка часу")
        let wheels = picker.pickerWheels
        XCTAssertTrue(wheelValue(of: wheels.element(boundBy: 0)).contains("22"), "Година на коліщатку: «\(wheelValue(of: wheels.element(boundBy: 0)))»")
        XCTAssertTrue(wheelValue(of: wheels.element(boundBy: 1)).contains("30"), "Хвилини на коліщатку: «\(wheelValue(of: wheels.element(boundBy: 1)))»")
        for day in weekdays {
            let circle = weekday(day, in: app)
            XCTAssertTrue(circle.waitForExistence(timeout: uiTimeout), "Немає кружечка дня \(day)")
            XCTAssertEqual(circle.isSelected, ["mon", "wed", "fri"].contains(day), "День \(day): вибраний — \(circle.isSelected)")
        }
        XCTAssertEqual(repeatToggle(in: app).value as? String, "0", "Повтор правила (вимкнено) не показано")

        let afterDuration = kindOption("afterDuration", in: app)
        reveal(afterDuration, in: app)
        select(afterDuration, what: "«Через певний час»")
        XCTAssertTrue(amountField(in: app).waitForExistence(timeout: uiTimeout), "Після вибору «Через певний час» немає поля числа")
        XCTAssertTrue(timePicker(in: app).waitForNonExistence(timeout: uiTimeout), "Після вибору «Через певний час» лишилося коліщатко")
        XCTAssertFalse(weekday("mon", in: app).exists, "Після вибору «Через певний час» лишилися дні")
        saveEditor(in: app)

        XCTAssertTrue(waitForSingleRow(withPrefix: "Через ", in: app), "Рядки: \(rowLabels(in: app))")
    }

    // MARK: - Кроки

    /// Запускає застосунок, додає перемикач «Газ горить» і відкриває його екран.
    @MainActor
    private func launchOnSwitchScreen(arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication.launchedForTesting(arguments: arguments)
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

    /// Крутить барабани коліщатка часу: перший — години, другий — хвилини.
    @MainActor
    private func setTime(hour: String, minute: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let picker = timePicker(in: app)
        XCTAssertTrue(picker.waitForExistence(timeout: uiTimeout), "Немає коліщатка часу", file: file, line: line)
        reveal(picker, in: app, file: file, line: line)
        let wheels = picker.pickerWheels
        XCTAssertEqual(wheels.count, 2, "Коліщатко часу не з двох барабанів", file: file, line: line)
        wheels.element(boundBy: 0).adjust(toPickerWheelValue: hour)
        wheels.element(boundBy: 1).adjust(toPickerWheelValue: minute)
        XCTAssertTrue(wheelValue(of: wheels.element(boundBy: 0)).contains(hour), "Година: «\(wheelValue(of: wheels.element(boundBy: 0)))»", file: file, line: line)
        XCTAssertTrue(wheelValue(of: wheels.element(boundBy: 1)).contains(minute), "Хвилини: «\(wheelValue(of: wheels.element(boundBy: 1)))»", file: file, line: line)
    }

    /// Натискає кружечок дня й чекає, поки він стане (не)вибраним.
    @MainActor
    private func toggleDay(_ day: String, expectSelected: Bool, in app: XCUIApplication,
                           file: StaticString = #filePath, line: UInt = #line) {
        let circle = weekday(day, in: app)
        XCTAssertTrue(circle.waitForExistence(timeout: uiTimeout), "Немає кружечка дня \(day)", file: file, line: line)
        reveal(circle, in: app, file: file, line: line)
        circle.tap()
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "selected == %@", NSNumber(value: expectSelected)), object: circle)
        XCTAssertEqual(
            XCTWaiter().wait(for: [expectation], timeout: uiTimeout), .completed,
            "Після натискання день \(day) не став \(expectSelected ? "вибраним" : "невибраним")", file: file, line: line
        )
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
    /// коліщатком і кнопками, щоб не крутити барабанів і не натискати.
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
        XCTAssertTrue(element.isHittable, "Елемент «\(element.label)» не видно навіть після прокрутки", file: file, line: line)
    }

    @MainActor
    private func kindOption(_ kind: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons[AccessibilityID.reminderKindOption(kind)]
    }

    @MainActor
    private func conditionOption(_ condition: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons[AccessibilityID.reminderConditionOption(condition)]
    }

    @MainActor
    private func weekday(_ day: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons[AccessibilityID.reminderWeekday(day)]
    }

    @MainActor
    private func timePicker(in app: XCUIApplication) -> XCUIElement {
        app.datePickers[AccessibilityID.reminderTimePicker]
    }

    @MainActor
    private func weekNote(in app: XCUIApplication) -> XCUIElement {
        element(AccessibilityID.reminderRepeatWeekNote, in: app)
    }

    @MainActor
    private func amountField(in app: XCUIApplication) -> XCUIElement {
        app.textFields[AccessibilityID.reminderAmountField]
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
    private func wheelValue(of wheel: XCUIElement) -> String {
        (wheel.value as? String) ?? ""
    }

    /// Дні в порядку на екрані: зверху вниз, у рядку — зліва направо (на великому шрифті кружечки
    /// можуть переноситися в кілька рядків).
    @MainActor
    private func dayOrderOnScreen(in app: XCUIApplication) -> [String] {
        var frames: [String: CGRect] = [:]
        for day in weekdays {
            frames[day] = weekday(day, in: app).frame
        }
        return weekdays.sorted { (lhs: String, rhs: String) -> Bool in
            let left = frames[lhs] ?? .zero
            let right = frames[rhs] ?? .zero
            if abs(left.midY - right.midY) > 1 {
                return left.midY < right.midY
            }
            return left.minX < right.minX
        }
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
        waitUntil(in: app) { self.rowLabels(in: app) == expected }
    }

    /// Чекає, поки лишиться один рядок правила, і він починається з `prefix`.
    @MainActor
    private func waitForSingleRow(withPrefix prefix: String, in app: XCUIApplication) -> Bool {
        waitUntil(in: app) {
            let labels = self.rowLabels(in: app)
            return labels.count == 1 && labels[0].hasPrefix(prefix)
        }
    }

    @MainActor
    private func waitUntil(in app: XCUIApplication, _ condition: () -> Bool) -> Bool {
        let deadline = Date.now.addingTimeInterval(uiTimeout)
        repeat {
            if condition() { return true }
            _ = app.buttons[AccessibilityID.reminderRow].waitForExistence(timeout: 0.5)
        } while Date.now < deadline
        return condition()
    }

    // MARK: - Заплановані сповіщення (центр у пам'яті)

    @MainActor
    private func probeValue(in app: XCUIApplication) -> String {
        (element(AccessibilityID.pendingRemindersProbe, in: app).value as? String) ?? "nil"
    }

    /// Чекає, поки в щупі буде хоч одне сповіщення і всі вони — з текстом `body`. Кількість і дати
    /// не перевіряються: їх визначає планувальник.
    @MainActor
    private func waitForProbeOnly(_ body: String, in app: XCUIApplication) -> Bool {
        XCTAssertTrue(
            element(AccessibilityID.pendingRemindersProbe, in: app).waitForExistence(timeout: uiTimeout),
            "Немає елемента pendingRemindersProbe (тестовий режим)"
        )
        return waitUntil(in: app) {
            let lines = self.probeValue(in: app).split(separator: "\n", omittingEmptySubsequences: false)
            return !lines.isEmpty && lines.allSatisfy { $0 == body }
        }
    }
}
