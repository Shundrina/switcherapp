import XCTest

/// Свайп «назад» з екрана «Повтори». Екран — із системною панеллю навігації, свайп назад — системний (рішення
/// 2026-12-06; свій жест за схованої панелі прибрано). Тести стежать, щоб поведінка жесту лишилася такою, як
/// очікує людина: жест, відпущений на півдорозі, не закриває екран; вертикальна прокрутка не стає жестом «назад»;
/// на головному вікні правила (корінь навігації, своя шапка без системної панелі) свайп від краю нічого не
/// закриває й не губить введеного; після повернення з «Повторів» — кнопкою чи свайпом — на головному вікні знову
/// немає системної панелі, свайп там безпечний, і «Зберегти» працює. Повний свайп назад перевіряє
/// `ReminderRepeatScreenUITests.testSwipeFromLeftEdgeReturnsFromRepeatScreen`.
final class ReminderRepeatSwipeUITests: XCTestCase {
    /// Скільки чекати, щоб переконатися, що чогось НЕ сталося.
    private let quietPeriod: TimeInterval = 3
    private let switchName = "Газ горить"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Нове правило → екран «Повтори» → палець біля лівого краю тягнеться повільно до 40 % ширини, зупиняється
    /// й відпускається → екран «Повтори» лишився (і повернувся на місце: системну «‹ Нагадування» можна натиснути,
    /// вона не зсунута вправо; панель навігації з заголовком «Повтори» на місці) → «‹ Нагадування» повертає на головне вікно → знову «Налаштувати повтори» → повний
    /// свайп від лівого краю → екран «Повтори» закрився, головне вікно на місці.
    @MainActor
    func testHalfSwipeReleasedKeepsRepeatScreen() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        app.openReminderRepeatSettings()
        let back = app.reminderRepeatBackButton
        XCTAssertTrue(waitUntilHittable(back), "Немає системної «‹ Нагадування» на екрані «Повтори» (панелі: \(app.navigationBarsDescription))")
        XCTAssertTrue(waitForSettledFrame(of: back), "Екран «Повтори» не доїхав на місце")
        let restingMinX = back.frame.minX

        swipeFromLeftEdgeAndRelease(at: 0.4, in: app)

        XCTAssertTrue(stays(app.reminderRepeatScreen, withoutBecoming: "exists == false", for: quietPeriod),
                      "Свайп, відпущений на 40 % ширини, закрив екран «Повтори»")
        XCTAssertTrue(waitUntilHittable(back), "Після відпущеного свайпу «‹ Нагадування» не можна натиснути")
        XCTAssertTrue(waitForSettledFrame(of: back), "Після відпущеного свайпу екран «Повтори» не зупинився")
        XCTAssertEqual(back.frame.minX, restingMinX, accuracy: 1,
                       "Після відпущеного свайпу екран «Повтори» не повернувся на місце (зсув по x)")
        app.expectReminderRepeatSystemNavigationBar()

        app.closeReminderRepeatSettings()

        app.openReminderRepeatSettings()
        app.swipeBackFromLeftEdge()
        XCTAssertTrue(app.reminderRepeatScreen.waitForNonExistence(timeout: uiTimeout),
                      "Після відпущеного свайпу й повторного відкриття повний свайп не закрив екран «Повтори»")
        XCTAssertTrue(app.buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
                      "Після повного свайпу не видно головного вікна правила (немає «Зберегти») — закрився весь аркуш?")
    }

    /// Нове правило → екран «Повтори» → вертикальна прокрутка вгору й униз посередині екрана, потім ще раз
    /// пальцем біля самого лівого краю з легким відхиленням вправо (як рука веде палець) → екран «Повтори»
    /// лишився на місці.
    ///
    /// Униз палець веде повільно й зупиняється перед тим, як відпустити. Вміст «Повторів» уміщається на екрані, тож
    /// жест униз — це ще й системний жест закриття аркуша: швидкий змах униз (`.fast`) закриває весь аркуш правила
    /// 5 з 5 разів — і на «Повторах», і на головному вікні правила, — а `.default` і `.slow` — 0 з 5 (перевірка
    /// 2026-12-14, iPhone 17e). Із `.default` жест біля порогу змаху, і під навантаженням симулятора аркуш зрідка
    /// закривався — це й були падіння «Прокрутка вниз … закрила екран «Повтори»» (за записом екрана закривався весь
    /// аркуш, переходу «назад» не було). Жест «назад» починається від руху пальця вбік, а не від швидкості, тож
    /// повільний жест униз перевіряє те саме, що й раніше. Жест угору лишається `.default` — саме він (з відхиленням
    /// вправо біля лівого краю) перевіряє, що вертикальна прокрутка не стає «назад»; його не уповільнювати: угору
    /// аркуш не закривається, а повільний жест перевіряв би менше. Що швидкий змах униз зі змінами аркуша не
    /// закриває, перевіряє `ReminderEditorSwipeDownUITests`.
    @MainActor
    func testVerticalScrollKeepsRepeatScreen() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        app.openReminderRepeatSettings()
        let back = app.reminderRepeatBackButton
        XCTAssertTrue(waitUntilHittable(back), "Немає системної «‹ Нагадування» на екрані «Повтори» (панелі: \(app.navigationBarsDescription))")

        // (x на початку, x у кінці) у частках ширини: посередині — і біля краю, звідки починається жест «назад».
        for (startX, endX) in [(0.5, 0.55), (0.02, 0.08)] {
            drag(in: app, fromX: startX, fromY: 0.75, toX: endX, toY: 0.3)
            expectRepeatScreenStays(after: "Прокрутка вгору (x \(startX)→\(endX))", in: app)
            drag(in: app, fromX: startX, fromY: 0.3, toX: endX, toY: 0.75, velocity: .slow, hold: 0.3)
            expectRepeatScreenStays(after: "Прокрутка вниз (x \(startX)→\(endX))", in: app)
        }

        app.revealInReminderSheet(back)
        XCTAssertTrue(waitForSettledFrame(of: back), "Екран «Повтори» не зупинився після прокрутки")
        XCTAssertLessThan(back.frame.minX, app.windows.element(boundBy: 0).frame.width * 0.25,
                          "Екран «Повтори» лишився зсунутим вправо після вертикальної прокрутки")
    }

    /// Нове правило → «Через» 45 → свайп від лівого краю вправо на головному вікні (як «назад» на інших
    /// екранах) → аркуш правила не закрився («Зберегти» є), «Через» — досі 45, речення — «через 45 хв»,
    /// екран «Повтори» не відкрився.
    @MainActor
    func testSwipeFromLeftEdgeOnMainEditorKeepsSheetAndInput() throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        let amount = app.textFields[AccessibilityID.reminderAmountField]
        replaceAmount(with: "45", in: app)
        let summary = app.anyElement(AccessibilityID.reminderSummary)
        let sentence = "Нагадаю через 45 хв, якщо досі увімкнено, а далі ще 2 рази кожні 10 хв."
        XCTAssertTrue(waitForPlainLabel(sentence, of: summary), "Речення до свайпу: «\(label(of: summary))»")

        app.swipeBackFromLeftEdge()

        let save = app.buttons[AccessibilityID.reminderEditorSaveButton]
        XCTAssertTrue(stays(save, withoutBecoming: "exists == false", for: quietPeriod),
                      "Свайп від лівого краю на головному вікні закрив аркуш правила")
        XCTAssertTrue(waitForValue("45", of: amount), "Після свайпу «Через»: «\(amount.value ?? "nil")» замість 45")
        XCTAssertTrue(waitForPlainLabel(sentence, of: summary), "Речення після свайпу: «\(label(of: summary))»")
        XCTAssertFalse(app.reminderRepeatScreen.exists, "Свайп на головному вікні відкрив екран «Повтори»")
        XCTAssertTrue(waitUntilHittable(app.buttons[AccessibilityID.reminderEditorCancelButton]),
                      "Після свайпу «Скасувати» не можна натиснути — головне вікно зсунуте?")
        app.expectReminderEditorOwnHeaderOnly()
    }

    // MARK: - Після повернення з «Повторів»

    /// Нове правило → «Повтори» (системна панель навігації) → «‹ Нагадування» → головне вікно без системної панелі
    /// навігації (своя шапка) → свайп від лівого краю на головному вікні → аркуш лишився →
    /// знову «Повтори» (системна панель) → повний свайп назад → головне вікно → «Зберегти» закриває аркуш, рядок правила з'явився.
    @MainActor
    func testEditorSwipeAfterReturningByBackButton() throws {
        try editorSwipeAfterReturning(bySwipe: false)
    }

    /// Те саме, але перший раз з «Повторів» повертаються свайпом від лівого краю, а не кнопкою.
    @MainActor
    func testEditorSwipeAfterReturningBySwipe() throws {
        try editorSwipeAfterReturning(bySwipe: true)
    }

    @MainActor
    private func editorSwipeAfterReturning(bySwipe: Bool) throws {
        let app = launchOnSwitchScreen()
        openNewReminderEditor(in: app)
        let save = app.buttons[AccessibilityID.reminderEditorSaveButton]

        app.openReminderRepeatSettings()
        app.expectReminderRepeatSystemNavigationBar()
        if bySwipe {
            app.swipeBackFromLeftEdge()
            XCTAssertTrue(app.reminderRepeatScreen.waitForNonExistence(timeout: uiTimeout), "Свайп назад не закрив екран «Повтори»")
            XCTAssertTrue(save.waitForExistence(timeout: uiTimeout), "Після свайпу назад не видно головного вікна правила")
        } else {
            app.closeReminderRepeatSettings()
        }
        XCTAssertTrue(waitUntilHittable(save), "Після повернення з «Повторів» «Зберегти» не можна натиснути")
        app.expectReminderEditorOwnHeaderOnly()

        app.swipeBackFromLeftEdge()
        XCTAssertTrue(stays(save, withoutBecoming: "exists == false", for: quietPeriod),
                      "Свайп від лівого краю на головному вікні (після повернення з «Повторів») закрив аркуш правила")
        XCTAssertFalse(app.reminderRepeatScreen.exists, "Свайп на головному вікні відкрив екран «Повтори»")
        XCTAssertTrue(waitUntilHittable(save), "Після свайпу на головному вікні «Зберегти» не можна натиснути — вікно зсунуте?")

        app.openReminderRepeatSettings()
        app.expectReminderRepeatSystemNavigationBar()
        app.swipeBackFromLeftEdge()
        XCTAssertTrue(app.reminderRepeatScreen.waitForNonExistence(timeout: uiTimeout),
                      "Після свайпу на головному вікні повний свайп не закрив екран «Повтори»")
        XCTAssertTrue(waitUntilHittable(save), "Після повного свайпу не видно головного вікна правила (немає «Зберегти»)")

        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: uiTimeout), "«Зберегти» не закрило вікно правила")
        let row = app.buttons[AccessibilityID.reminderRow].firstMatch
        let expectedRow = "Через 30 хв, коли увімкнено · 2 рази кожні 10 хв"
        XCTAssertTrue(waitForPlainLabel(expectedRow, of: row), "Рядок правила після «Зберегти»: «\(label(of: row))»")
    }

    // MARK: - Жести

    /// Палець біля лівого краю (як у `swipeBackFromLeftEdge()`), повільно тягнеться вправо до частки `fraction`
    /// ширини, тримається там (швидкість у мить відпускання — нуль, тож UIKit вирішує лише за пройденою
    /// відстанню) і відпускається.
    @MainActor
    private func swipeFromLeftEdgeAndRelease(at fraction: CGFloat, in app: XCUIApplication) {
        let window = app.windows.element(boundBy: 0)
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: fraction, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.5)
    }

    /// Перетягування пальцем між точками у частках вікна; `hold` — скільки палець стоїть у кінці, перш ніж відпустити.
    @MainActor
    private func drag(in app: XCUIApplication, fromX: CGFloat, fromY: CGFloat, toX: CGFloat, toY: CGFloat,
                      velocity: XCUIGestureVelocity = .default, hold: TimeInterval = 0.05) {
        let window = app.windows.element(boundBy: 0)
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: fromX, dy: fromY))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: toX, dy: toY))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: velocity, thenHoldForDuration: hold)
    }

    // MARK: - Перевірки

    /// Екран «Повтори» не зник за `quietPeriod`. Якщо зник — у повідомленні сказано, що сталося: перехід «назад» на
    /// головне вікно правила (є «Зберегти») чи закриття всього аркуша правила (видно екран перемикача).
    @MainActor
    private func expectRepeatScreenStays(after gesture: String, in app: XCUIApplication,
                                         file: StaticString = #filePath, line: UInt = #line) {
        guard !stays(app.reminderRepeatScreen, withoutBecoming: "exists == false", for: quietPeriod) else { return }
        // Головне вікно після переходу «назад» з'являється з анімацією — чекати, а не читати одразу.
        let outcome = app.buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: 2)
            ? "перехід «назад» на головне вікно правила"
            : "закрився весь аркуш правила (видно екран перемикача)"
        XCTFail("\(gesture) закрила екран «Повтори»: \(outcome)", file: file, line: line)
    }

    /// Чекає, поки рамка елемента перестане рухатися (анімація переходу чи повернення скінчилася).
    @MainActor
    private func waitForSettledFrame(of element: XCUIElement) -> Bool {
        var previous = CGRect.null
        return waitForCondition {
            let frame = element.frame
            defer { previous = frame }
            return element.exists && frame == previous
        }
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
        for _ in 0..<5 where !add.isHittable {
            app.scrollSwitchScreenUpAboveKeyboard(file: file, line: line)
        }
        XCTAssertTrue(add.isHittable, "Кнопку «Додати нагадування» не видно навіть після прокрутки", file: file, line: line)
        add.tap()
        XCTAssertTrue(
            app.buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
            "Вікно правила не відкрилося", file: file, line: line
        )
    }

    /// Стирає «Через» і вводить `text` з екранної числової клавіатури; потім ховає клавіатуру «Готово».
    @MainActor
    private func replaceAmount(with text: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let field = app.textFields[AccessibilityID.reminderAmountField]
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Немає поля «Через»", file: file, line: line)
        app.revealInReminderSheet(field, file: file, line: line)
        // Біля правого краю: курсор стає в кінець тексту, тож `clearText()` стирає все.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: uiTimeout), "Клавіатура не відкрилася", file: file, line: line)
        field.clearText()
        field.typeText(text)
        XCTAssertTrue(waitForValue(text, of: field), "У полі «\(field.value ?? "nil")» замість «\(text)»", file: file, line: line)
        let done = app.buttons[AccessibilityID.reminderAmountDoneButton]
        XCTAssertTrue(done.waitForExistence(timeout: uiTimeout), "Немає «Готово» над клавіатурою", file: file, line: line)
        done.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: uiTimeout), "Клавіатура не сховалася після «Готово»", file: file, line: line)
    }
}
