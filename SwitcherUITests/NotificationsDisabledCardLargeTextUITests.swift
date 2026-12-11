import XCTest

/// Найбільший шрифт: картка «Сповіщення вимкнено» на головному не виходить за екран і картку, кнопки «Відкрити
/// Параметри» й «Не зараз» не налазять одна на одну, і обидві можна натиснути. Проганяти й на найвужчому iPhone
/// (iPhone SE, 375 pt). Чи не обрізано текст трикрапкою, XCUITest не бачить (мітка завжди повна) — це
/// перевіряє tester на знімку.
final class NotificationsDisabledCardLargeTextUITests: XCTestCase {
    private let switchName = "Газ горить"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testMainScreenCardButtonsFitAtLargestFont() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsDenied] + largestFontLaunchArguments)
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        app.addReminderFromSwitchScreen()
        app.goBackToList()

        let card = app.notificationsDisabledCard
        XCTAssertTrue(card.waitForExistence(timeout: uiTimeout), "Немає картки «Сповіщення вимкнено» на головному")
        let list = app.collectionViews.firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: uiTimeout), "Немає списку на головному")
        let screen = app.windows.element(boundBy: 0).frame

        let settings = app.buttons[AccessibilityID.notificationsDisabledCardSettingsButton]
        let notNow = app.buttons[AccessibilityID.notificationsDisabledCardNotNowButton]
        for (button, name) in [(settings, "Відкрити Параметри"), (notNow, "Не зараз")] {
            XCTAssertTrue(button.waitForExistence(timeout: uiTimeout), "Немає кнопки «\(name)»")
            revealWithoutMomentum(button, below: list.frame.minY, in: app)
            XCTAssertTrue(button.isHittable, "«\(name)» не можна натиснути")
            let frame = button.frame
            XCTAssertGreaterThanOrEqual(frame.minX + layoutTolerance, screen.minX, "«\(name)» виходить за лівий край екрана: \(frame)")
            XCTAssertLessThanOrEqual(frame.maxX, screen.maxX + layoutTolerance, "«\(name)» виходить за правий край екрана: \(frame)")
            XCTAssertGreaterThanOrEqual(frame.minX + layoutTolerance, card.frame.minX, "«\(name)» виходить за картку: \(frame), картка \(card.frame)")
            XCTAssertLessThanOrEqual(frame.maxX, card.frame.maxX + layoutTolerance, "«\(name)» виходить за картку: \(frame), картка \(card.frame)")        }
        XCTAssertFalse(settings.frame.intersects(notNow.frame.insetBy(dx: layoutTolerance, dy: layoutTolerance)),
                       "Кнопки налазять одна на одну: \(settings.frame) і \(notNow.frame)")
    }
}
