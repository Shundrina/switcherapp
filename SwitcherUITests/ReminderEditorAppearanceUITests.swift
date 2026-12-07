import XCTest

/// Галерея знімків вікна правила (редизайн, варіант Г) для ручного огляду: шість кольорів перемикача у світлій
/// і темній темі, а також найбільший шрифт (accessibility XXXL). Знімки прикладаються до результатів тесту
/// (`lifetime = .keepAlways`) і дістаються з `.xcresult` (`xcrun xcresulttool export attachments`). Вигляд
/// оцінює людина чи `tester`; асертами тут перевіряється лише те, що знімки зроблено в потрібному стані
/// (повтор увімкнено, найбільший шрифт справді діє), що рядок «Налаштувати повтори» та системна кнопка
/// «‹ Нагадування» вміщаються по ширині екрана і що на екрані «Повтори» — системна панель навігації із
/// заголовком «Повтори», а на головному вікні її немає (рішення 2026-12-06).
final class ReminderEditorAppearanceUITests: XCTestCase {
    /// Кольори перемикача (`SwitchTone.rawValue`) у порядку вибору на екрані додавання.
    private let tones = ["amber", "coral", "mint", "sky", "lilac", "pink"]

    /// Найбільший розмір шрифту: системний аргумент UIKit, діє лише на процес застосунку.
    private let largestFontArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Вмикає тему симулятора й після тесту повертає ту, що була, щоб не впливати на інші тести.
    /// `XCUIDevice` — на головному акторі, тож не в (неізольованих) `setUp` / `tearDown`, а тут і в блоці завершення.
    @MainActor
    private func useAppearance(_ appearance: XCUIDevice.Appearance) {
        let original = XCUIDevice.shared.appearance
        addTeardownBlock { @MainActor in
            XCUIDevice.shared.appearance = original
        }
        XCUIDevice.shared.appearance = appearance
    }

    // MARK: - Кольори

    @MainActor
    func testColorsLight() throws {
        try shootAllColors(appearance: .light, theme: "light")
    }

    @MainActor
    func testColorsDark() throws {
        try shootAllColors(appearance: .dark, theme: "dark")
    }

    // MARK: - Найбільший шрифт

    @MainActor
    func testLargestFontLight() throws {
        try shootLargestFont(appearance: .light, theme: "light")
    }

    @MainActor
    func testLargestFontDark() throws {
        try shootLargestFont(appearance: .dark, theme: "dark")
    }

    // MARK: - Сценарії

    /// Для кожного кольору: перемикач цього кольору → нове правило (повтор увімкнено за замовчуванням) →
    /// знімок головного вікна (і, якщо «Налаштувати повтори» не видно одразу, — ще й прокрученого) →
    /// екран «Повтори» → знімок → «Скасувати» → список.
    @MainActor
    private func shootAllColors(appearance: XCUIDevice.Appearance, theme: String) throws {
        useAppearance(appearance)
        let app = XCUIApplication.launchedForTesting()

        for (index, tone) in tones.enumerated() {
            let name = "Колір \(index + 1)"
            addSwitch(named: name, tone: tone, in: app)
            app.openSwitch(named: name)
            openNewReminderEditor(in: app)
            expectRepeatOn(in: app)
            app.expectReminderEditorOwnHeaderOnly()
            let prefix = "\(theme)_\(index + 1)-\(tone)"

            settle(app.anyElement(AccessibilityID.reminderSummary))
            attachScreenshot(of: app, named: "\(prefix)_1-main")
            let row = app.reminderRepeatSettingsRow
            if !row.isHittable {
                app.revealInReminderSheet(row)
                settle(row)
                attachScreenshot(of: app, named: "\(prefix)_2-main-scrolled")
            }
            expectFitsScreenWidth(row, what: "Рядок «Налаштувати повтори»", in: app)

            app.openReminderRepeatSettings()
            app.expectReminderRepeatSystemNavigationBar()
            let back = app.reminderRepeatBackButton
            settle(back)
            attachScreenshot(of: app, named: "\(prefix)_3-repeats")
            expectFitsScreenWidth(back, what: "Системна «‹ Нагадування»", in: app)

            app.closeReminderRepeatSettings()
            cancelEditor(in: app)
            app.goBackToList()
        }
    }

    /// Найбільший шрифт, колір за замовчуванням (бурштин): головне вікно згори → прокручене до «Налаштувати
    /// повтори» → екран «Повтори» згори → прокручений донизу (до пояснення).
    @MainActor
    private func shootLargestFont(appearance: XCUIDevice.Appearance, theme: String) throws {
        useAppearance(appearance)
        let app = XCUIApplication.launchedForTesting(arguments: largestFontArguments)
        let name = "Газ горить"
        app.addSwitch(named: name)
        app.openSwitch(named: name)
        openNewReminderEditor(in: app)
        expectRepeatOn(in: app)
        expectAccessibilitySizeLayout(in: app)
        app.expectReminderEditorOwnHeaderOnly()
        let prefix = "\(theme)_xxxl"

        settle(app.anyElement(AccessibilityID.reminderSummary))
        attachScreenshot(of: app, named: "\(prefix)_1-main-top")
        let row = app.reminderRepeatSettingsRow
        // Увесь рядок разом зі значенням під назвою, а не лише його середина.
        scrollUntilBottomVisible(of: row, in: app)
        settle(row)
        attachScreenshot(of: app, named: "\(prefix)_2-main-repeat-row")
        expectFitsScreenWidth(row, what: "Рядок «Налаштувати повтори»", in: app)

        app.openReminderRepeatSettings()
        app.expectReminderRepeatSystemNavigationBar()
        let back = app.reminderRepeatBackButton
        settle(back)
        attachScreenshot(of: app, named: "\(prefix)_3-repeats-top")
        expectFitsScreenWidth(back, what: "Системна «‹ Нагадування»", in: app)

        let explanation = app.anyElement(AccessibilityID.reminderRepeatExplanation)
        XCTAssertTrue(explanation.waitForExistence(timeout: uiTimeout), "Немає пояснення внизу екрана «Повтори»")
        scrollUntilBottomVisible(of: explanation, in: app)
        settle(explanation)
        attachScreenshot(of: app, named: "\(prefix)_4-repeats-bottom")
    }

    // MARK: - Перевірки

    /// Повтор нового правила увімкнено (так за замовчуванням для хвилин), тож є рядок «Налаштувати повтори».
    @MainActor
    private func expectRepeatOn(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let toggle = app.switches[AccessibilityID.reminderRepeatToggle]
        XCTAssertTrue(toggle.waitForExistence(timeout: uiTimeout), "Немає перемикача «Повторювати»", file: file, line: line)
        XCTAssertTrue(waitForValue("1", of: toggle), "«Повторювати» вимкнено — знімок був би без рядка «Налаштувати повтори»", file: file, line: line)
        XCTAssertTrue(app.reminderRepeatSettingsRow.waitForExistence(timeout: uiTimeout), "Немає рядка «Налаштувати повтори»", file: file, line: line)
    }

    /// Найбільший шрифт справді діє: на розмірах доступності вибір типу — стовпчиком («У певний час» під
    /// «Через певний час»), а не рядком. Без цього знімки «xxxl» були б звичайного розміру.
    @MainActor
    private func expectAccessibilitySizeLayout(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let afterDuration = app.buttons[AccessibilityID.reminderKindOption("afterDuration")]
        let atTime = app.buttons[AccessibilityID.reminderKindOption("atTime")]
        XCTAssertTrue(atTime.waitForExistence(timeout: uiTimeout), "Немає вибору типу правила", file: file, line: line)
        XCTAssertGreaterThanOrEqual(atTime.frame.minY, afterDuration.frame.maxY - 1,
                                    "Вибір типу — рядком: найбільший шрифт не застосовано (аргумент запуску не подіяв?)", file: file, line: line)
    }

    /// Рамка елемента не виходить за ліву й праву межі вікна. Обрізання тексту всередині рамки асертом
    /// не видно (мітка доступності — повний текст) — його показують знімки.
    @MainActor
    private func expectFitsScreenWidth(_ element: XCUIElement, what: String, in app: XCUIApplication,
                                       file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: uiTimeout), "Немає: \(what)", file: file, line: line)
        let screen = app.windows.element(boundBy: 0).frame
        let frame = element.frame
        XCTAssertGreaterThanOrEqual(frame.minX, screen.minX - layoutTolerance,
                                    "\(what) виходить за лівий край екрана: \(frame) у \(screen)", file: file, line: line)
        XCTAssertLessThanOrEqual(frame.maxX, screen.maxX + layoutTolerance,
                                 "\(what) виходить за правий край екрана: \(frame) у \(screen)", file: file, line: line)
    }

    /// Гортає аркуш угору, доки низ елемента не стане видно повністю (`revealInReminderSheet` дивиться лише
    /// на центр, а високий текст на найбільшому шрифті буває видно частково). Палець ставиться на видимий
    /// напис, а не на праве поле, як у `revealInReminderSheet`: на найбільшому шрифті жест по полю час від часу
    /// спрацьовував як натискання на кнопку-варіант поруч («год» замість «хв» у «Через»).
    @MainActor
    private func scrollUntilBottomVisible(of element: XCUIElement, in app: XCUIApplication,
                                          file: StaticString = #filePath, line: UInt = #line) {
        let screen = app.windows.element(boundBy: 0).frame
        for _ in 0..<12 where element.frame.maxY > screen.maxY - 8 {
            guard let grip = scrollGrip(in: app, screen: screen) else {
                XCTFail("Немає видимого напису, за який можна прокрутити аркуш", file: file, line: line)
                return
            }
            let start = grip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let distance = min(screen.height * 0.4, max(grip.frame.midY - screen.minY - 120, 40))
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -distance)),
                        withVelocity: .default, thenHoldForDuration: 0.05)
        }
        XCTAssertLessThanOrEqual(element.frame.maxY, screen.maxY, "Низ «\(element.label)» не видно навіть після прокрутки",
                                 file: file, line: line)
    }

    /// Найнижчий видимий напис без дії (речення, підписи полів, пояснення, приклад сповіщення) — за нього
    /// можна тягнути, нічого не натиснувши.
    @MainActor
    private func scrollGrip(in app: XCUIApplication, screen: CGRect) -> XCUIElement? {
        let onRepeatScreen = app.reminderRepeatScreen.exists
        let ids = onRepeatScreen
            ? [AccessibilityID.reminderRepeatSummary, AccessibilityID.reminderRepeatExplanation]
            : [AccessibilityID.reminderSummary, AccessibilityID.reminderNotificationPreview]
        // «Повтори» — заголовок на системній панелі навігації: за нього вміст не прокрутити.
        let captions = onRepeatScreen ? ["Скільки разів", "Кожні"] : ["Коли", "Через", "Повторювати"]
        let candidates = ids.map { app.anyElement($0) } + captions.map { app.staticTexts[$0] }
        return candidates
            .filter { $0.exists && $0.isHittable && $0.frame.midY > screen.minY + 160 && $0.frame.midY < screen.maxY - 40 }
            .max { $0.frame.midY < $1.frame.midY }
    }

    // MARK: - Знімки

    /// Перед знімком: усе ще стан нового правила за замовчуванням — жести прокрутки нічого випадково не натиснули.
    @MainActor
    private func attachScreenshot(of app: XCUIApplication, named name: String,
                                  file: StaticString = #filePath, line: UInt = #line) {
        let selected: [(id: String, what: String)]
        let values: [(id: String, value: String)]
        if app.reminderRepeatScreen.exists {
            selected = [(AccessibilityID.reminderRepeatCountOption("count"), "«Кількість»"),
                        (AccessibilityID.reminderRepeatIntervalUnitOption("minutes"), "«хв» у «Кожні»")]
            values = [(AccessibilityID.reminderRepeatCountField, "2"), (AccessibilityID.reminderRepeatIntervalField, "10")]
        } else {
            selected = [(AccessibilityID.reminderKindOption("afterDuration"), "«Через певний час»"),
                        (AccessibilityID.reminderConditionOption("on"), "«Коли увімкнено»"),
                        (AccessibilityID.reminderUnitOption("minutes"), "«хв» у «Через»")]
            values = [(AccessibilityID.reminderAmountField, "30")]
        }
        for (id, what) in selected {
            XCTAssertTrue(app.buttons[id].isSelected, "\(name): не вибрано \(what) — прокрутка щось натиснула?", file: file, line: line)
        }
        for (id, value) in values {
            let field = app.textFields[id]
            XCTAssertEqual(field.value as? String, value, "\(name): у полі \(id) не значення за замовчуванням", file: file, line: line)
        }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Чекає, поки рамка елемента перестане рухатися (аркуш догорнувся, перехід чи прокрутка скінчилися).
    @MainActor
    private func settle(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: uiTimeout), "Немає елемента для знімка", file: file, line: line)
        var previous = CGRect.null
        let settled = waitForCondition {
            let frame = element.frame
            defer { previous = frame }
            return frame == previous
        }
        XCTAssertTrue(settled, "Екран не зупинився перед знімком", file: file, line: line)
    }

    // MARK: - Кроки

    /// Екран додавання: назва → «Готово» на клавіатурі → колір `tone` → «Додати» → рядок у списку.
    @MainActor
    private func addSwitch(named name: String, tone: String, in app: XCUIApplication,
                           file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.addSwitchButton.waitForExistence(timeout: uiTimeout), "Немає кнопки додавання в списку", file: file, line: line)
        app.addSwitchButton.tapAfterSystemBanner(file: file, line: line)
        let field = app.addSwitchNameField
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Немає поля назви на екрані додавання", file: file, line: line)
        XCTAssertTrue(waitUntilHittable(app.buttons[AccessibilityID.addSwitchSaveButton]), "Екран додавання не показано повністю", file: file, line: line)
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: uiTimeout), "Клавіатура не відкрилася", file: file, line: line)
        field.typeText(name)
        field.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: uiTimeout), "Клавіатура не сховалася", file: file, line: line)

        let option = app.buttons[AccessibilityID.toneOption(tone)]
        XCTAssertTrue(waitUntilHittable(option), "Не видно кольору \(tone)", file: file, line: line)
        option.tap()
        XCTAssertTrue(waitForSelected(option), "Натискання не обрало колір \(tone)", file: file, line: line)

        app.buttons[AccessibilityID.addSwitchSaveButton].tap()
        XCTAssertTrue(app.row(named: name).waitForExistence(timeout: uiTimeout), "Рядок «\(name)» не з'явився в списку", file: file, line: line)
    }

    @MainActor
    private func openNewReminderEditor(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let add = app.buttons[AccessibilityID.addReminderButton]
        XCTAssertTrue(add.waitForExistence(timeout: uiTimeout), "Немає кнопки «Додати нагадування»", file: file, line: line)
        for _ in 0..<8 where !add.isHittable {
            app.scrollSwitchScreenUpAboveKeyboard(file: file, line: line)
        }
        XCTAssertTrue(add.isHittable, "Кнопку «Додати нагадування» не видно навіть після прокрутки", file: file, line: line)
        add.tap()
        XCTAssertTrue(
            app.buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
            "Вікно правила не відкрилося", file: file, line: line
        )
    }

    @MainActor
    private func cancelEditor(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let cancel = app.buttons[AccessibilityID.reminderEditorCancelButton]
        XCTAssertTrue(cancel.waitForExistence(timeout: uiTimeout), "Немає «Скасувати» у вікні правила", file: file, line: line)
        app.revealInReminderSheet(cancel, file: file, line: line)
        cancel.tap()
        XCTAssertTrue(
            app.buttons[AccessibilityID.reminderEditorSaveButton].waitForNonExistence(timeout: uiTimeout),
            "Вікно правила не закрилося після «Скасувати»", file: file, line: line
        )
    }
}
