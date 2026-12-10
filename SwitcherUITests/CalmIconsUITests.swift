import XCTest

/// Спокійніші значки (варіант Б, рішення 2026-12-09): значок — SF Symbol або власний символ, вибраний
/// у сітці чи на екрані «Усі значки», показується в рядку списку й на картці екрана перемикача; у прикладі
/// сповіщення значка немає. Значки шукаються за назвою символу (`iconOption_leaf`, `allIconsOption_custom.kettle`),
/// а що саме показано — за міткою VoiceOver (українська назва значка).
final class CalmIconsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Екран перемикача: основний «Рослина» (`leaf`) у сітці → обрано, на картці кружечок з «Рослина» →
    /// назад до списку → рядок починається з «Рослина» (VoiceOver читає значок першим).
    @MainActor
    func testFeaturedIconFromGridAppearsOnCardAndInRow() throws {
        let app = XCUIApplication.launchedForTesting()
        let name = "Полила квіти"
        app.addSwitch(named: name)
        app.openSwitch(named: name)

        selectIcon("leaf", onSwitchScreenOf: app)
        expectCardIcon("Рослина", in: app)

        app.goBackToList()
        expectRowIcon("Рослина", ofSwitch: name, in: app)
    }

    /// Екран перемикача: «…» → «Усі значки» → власний «Чайник» (`custom.kettle`, розділ «Кухня») → екран
    /// закрився, «Чайник» у восьмій комірці замість «…» й обраний, на картці кружечок з «Чайник» → назад
    /// до списку → рядок починається з «Чайник».
    @MainActor
    func testCustomIconFromAllIconsAppearsInGridOnCardAndInRow() throws {
        let app = XCUIApplication.launchedForTesting()
        let name = "Вода для чаю"
        app.addSwitch(named: name)
        app.openSwitch(named: name)

        let more = app.buttons[AccessibilityID.iconOptionMore]
        XCTAssertTrue(more.waitForExistence(timeout: uiTimeout), "Немає восьмої комірки «…»")
        reveal(more, below: switchScreenTop(in: app), in: app)
        more.tap()

        let kettle = app.buttons[AccessibilityID.allIconsOption("custom.kettle")]
        XCTAssertTrue(kettle.waitForExistence(timeout: uiTimeout), "«…» не відкрило «Усі значки» (немає «Чайник»)")
        revealOnAllIcons(kettle, in: app)
        XCTAssertEqual(kettle.label, "Чайник", "Мітка VoiceOver значка custom.kettle в «Усіх значках»")
        XCTAssertFalse(kettle.isSelected, "«Чайник» уже виділено в «Усіх значках» — тест не перевірить вибір")
        kettle.tap()
        XCTAssertTrue(kettle.waitForNonExistence(timeout: uiTimeout), "Вибір «Чайник» не закрив «Усі значки»")

        let eighth = app.buttons[AccessibilityID.iconOption("custom.kettle")]
        XCTAssertTrue(eighth.waitForExistence(timeout: uiTimeout), "У восьмій комірці немає «Чайник»")
        XCTAssertTrue(waitForSelected(eighth), "Восьму комірку з «Чайник» не обрано")
        XCTAssertEqual(eighth.label, "Чайник", "Мітка VoiceOver восьмої комірки")
        XCTAssertFalse(more.exists, "Замість «Чайник» у восьмій комірці лишилося «…»")
        expectCardIcon("Чайник", in: app)

        app.goBackToList()
        expectRowIcon("Чайник", ofSwitch: name, in: app)
    }

    /// Перемикач зі значком «Вогонь» → «Додати нагадування» → рядок прикладу сповіщення — лише назва й текст:
    /// «Сповіщення: Газ горить · Увімкнено вже 30 хв», без значка (ні емодзі, ні назви символу).
    @MainActor
    func testNotificationPreviewHasNoIcon() throws {
        let app = XCUIApplication.launchedForTesting()
        let name = "Газ горить"
        app.addSwitch(named: name)
        app.openSwitch(named: name)
        selectIcon("flame", onSwitchScreenOf: app)

        let add = app.buttons[AccessibilityID.addReminderButton]
        XCTAssertTrue(add.waitForExistence(timeout: uiTimeout), "Немає кнопки «Додати нагадування»")
        reveal(add, below: switchScreenTop(in: app), in: app)
        add.tap()
        XCTAssertTrue(app.buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
                      "Вікно правила не відкрилося")

        let preview = app.anyElement(AccessibilityID.reminderNotificationPreview)
        XCTAssertTrue(preview.waitForExistence(timeout: uiTimeout), "Немає рядка прикладу сповіщення")
        XCTAssertTrue(waitForNotificationPreview(switchName: name, body: "Увімкнено вже 30 хв", in: app),
                      "Рядок прикладу сповіщення: «\(notificationPreviewLabel(in: app))»")
    }

    // MARK: - Допоміжне

    /// Кружечок зі значком на картці екрана перемикача має мітку VoiceOver `title`.
    @MainActor
    private func expectCardIcon(_ title: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let icon = app.anyElement(AccessibilityID.switchScreenIcon)
        XCTAssertTrue(icon.waitForExistence(timeout: uiTimeout), "Немає значка на картці екрана перемикача", file: file, line: line)
        XCTAssertTrue(waitForLabel(title, of: icon), "Значок на картці: «\(icon.label)», а має бути «\(title)»", file: file, line: line)
    }

    /// Мітка рядка списку (кнопка відкриття) починається з назви значка `title`, далі — назва перемикача.
    @MainActor
    private func expectRowIcon(_ title: String, ofSwitch name: String, in app: XCUIApplication,
                               file: StaticString = #filePath, line: UInt = #line) {
        let open = app.row(named: name).buttons[AccessibilityID.switchRowOpenButton]
        XCTAssertTrue(open.waitForExistence(timeout: uiTimeout), "Немає рядка «\(name)»", file: file, line: line)
        let label = plainText(open.label)
        XCTAssertTrue(label.hasPrefix(title), "Мітка рядка «\(label)» не починається зі значка «\(title)»", file: file, line: line)
        XCTAssertTrue(label.contains(name), "У мітці рядка «\(label)» немає назви «\(name)»", file: file, line: line)
    }

    /// Прокручує екран «Усі значки» вгору, поки `element` не стане доступним для натискання.
    @MainActor
    private func revealOnAllIcons(_ element: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let window = app.windows.element(boundBy: 0)
        let origin = window.coordinate(withNormalizedOffset: .zero)
        for _ in 0..<6 where !element.isHittable {
            let start = origin.withOffset(CGVector(dx: window.frame.maxX - 6, dy: window.frame.height * 0.75))
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -window.frame.height * 0.3)),
                        withVelocity: .default, thenHoldForDuration: 0.05)
        }
        XCTAssertTrue(element.isHittable, "Не видно «\(element.label)» на екрані «Усі значки»", file: file, line: line)
    }
}
