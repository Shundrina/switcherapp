import UIKit
import XCTest

/// Найбільший шрифт на найвужчому iPhone (iPhone SE, 375 pt): тексти карток «Нагадування не прийдуть» (головний
/// і екран перемикача) і «Перемикайте просто зі сповіщення» (екран перемикача) переносяться лише цілими словами.
/// Знахідка tester 2026-12-11: на «iPhone SE narrow» з accessibility XXXL заголовки рвуться посеред слова
/// («Нагадуванн / я не / прийдуть», «Перемикайт / е просто…») — `.wrapsWholeWords()` є, але слово ширше за рядок.
///
/// Цілі слова перевіряються пікселями (`WholeWords`, як у `LargeTextWholeWordsUITests`): ширини «слів» на знімку
/// мають збігатися зі словами тексту, намальованими тестом тим самим шрифтом. Кегль, яким текст стоїть на екрані,
/// тест не фіксує: шукає серед кеглів стилю від найбільшого (accessibility XXXL) до звичайного (large) з кроком
/// 0,5 pt той, з яким збігаються всі частини тексту. Тож тест не вимагає саме accessibility XXXL і пройде, хоч би
/// як слово вмістили (менший кегль на великих розмірах, ширший рядок) — аби не порване. Порване слово дає зайвий
/// шматок на знімку, і кількість шматків не збігається з кількістю слів за жодного кегля.
///
/// Тести — у світлій темі. Проганяти на «iPhone SE narrow» (375 pt); на ширших екранах вони теж мають проходити.
final class NotificationCardsWholeWordsUITests: XCTestCase {
    private let switchName = "Газ горить"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Заголовки

    /// Без дозволу, головний екран: заголовок «Нагадування не прийдуть» — цілими словами.
    @MainActor
    func testDisabledCardTitleIsWholeWordsOnMainScreen() throws {
        let (app, top) = openMainScreenWithDisabledCard()
        try expectWholeWords(of: app.anyElement(AccessibilityID.notificationsDisabledCardTitle), style: .headline, weight: .semibold,
                             what: "Заголовок картки «вимкнено» на головному", below: top, in: app)
    }

    /// Без дозволу, екран перемикача: заголовок «Нагадування не прийдуть» — цілими словами.
    @MainActor
    func testDisabledCardTitleIsWholeWordsOnSwitchScreen() throws {
        let app = openSwitchScreenWithDisabledCard()
        try expectWholeWords(of: app.anyElement(AccessibilityID.notificationsDisabledCardTitle), style: .headline, weight: .semibold,
                             what: "Заголовок картки «вимкнено» на екрані перемикача", below: switchScreenTop(in: app), in: app)
    }

    /// З дозволом, екран перемикача після першого правила: заголовок підказки «Перемикайте просто зі сповіщення» —
    /// цілими словами.
    @MainActor
    func testActionsHintTitleIsWholeWords() throws {
        let app = openSwitchScreenWithActionsHint()
        try expectWholeWords(of: app.anyElement(AccessibilityID.notificationActionsHintTitle), style: .headline, weight: .semibold,
                             what: "Заголовок підказки про кнопки", below: switchScreenTop(in: app), in: app)
    }

    // MARK: - Решта текстів карток

    /// Без дозволу, головний екран: опис «Сповіщення для Switcher вимкнено в Параметрах.», «Відкрити Параметри»
    /// і «Не зараз» — цілими словами.
    @MainActor
    func testDisabledCardTextsAreWholeWordsOnMainScreen() throws {
        let (app, top) = openMainScreenWithDisabledCard()
        try expectWholeWords(of: app.anyElement(AccessibilityID.notificationsDisabledCardMessage), style: .subheadline, weight: .regular,
                             what: "Опис картки «вимкнено» на головному", below: top, in: app)
        try expectWholeWords(ofPill: app.buttons[AccessibilityID.notificationsDisabledCardSettingsButton],
                             what: "«Відкрити Параметри» на головному", below: top, in: app)
        try expectWholeWords(of: app.buttons[AccessibilityID.notificationsDisabledCardNotNowButton], style: .subheadline, weight: .semibold,
                             what: "«Не зараз» на головному", below: top, in: app)
    }

    /// Без дозволу, екран перемикача: опис і «Відкрити Параметри» — цілими словами.
    @MainActor
    func testDisabledCardTextsAreWholeWordsOnSwitchScreen() throws {
        let app = openSwitchScreenWithDisabledCard()
        let top = switchScreenTop(in: app)
        try expectWholeWords(of: app.anyElement(AccessibilityID.notificationsDisabledCardMessage), style: .subheadline, weight: .regular,
                             what: "Опис картки «вимкнено» на екрані перемикача", below: top, in: app)
        try expectWholeWords(ofPill: app.buttons[AccessibilityID.notificationsDisabledCardSettingsButton],
                             what: "«Відкрити Параметри» на екрані перемикача", below: top, in: app)
    }

    /// З дозволом: опис підказки («Затисніть сповіщення — з'являться кнопки «Перемкнути» і «Нагадати через 10 хв».»)
    /// і «Зрозуміло» — цілими словами.
    @MainActor
    func testActionsHintTextsAreWholeWords() throws {
        let app = openSwitchScreenWithActionsHint()
        let top = switchScreenTop(in: app)
        try expectWholeWords(of: app.anyElement(AccessibilityID.notificationActionsHintMessage), style: .subheadline, weight: .regular,
                             what: "Опис підказки про кнопки", below: top, in: app)
        try expectWholeWords(ofPill: app.buttons[AccessibilityID.notificationActionsHintDismissButton],
                             what: "«Зрозуміло»", below: top, in: app)
    }

    // MARK: - Кроки

    /// Найбільший шрифт, без дозволу: перемикач з правилом → назад на головний, де картка «вимкнено» — першим
    /// рядком списку. Повертає застосунок і верх видимої частини списку (під нерухомою шапкою).
    @MainActor
    private func openMainScreenWithDisabledCard() -> (XCUIApplication, CGFloat) {
        let app = launchInLightTheme(arguments: [LaunchArgument.notificationsDenied] + largestFontLaunchArguments)
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        app.addReminderFromSwitchScreen()
        app.goBackToList()
        XCTAssertTrue(app.notificationsDisabledCard.waitForExistence(timeout: uiTimeout), "Немає картки «вимкнено» на головному")
        let list = app.collectionViews.firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: uiTimeout), "Немає списку на головному")
        return (app, list.frame.minY)
    }

    /// Найбільший шрифт, без дозволу: екран перемикача з правилом, над правилами — картка «вимкнено».
    @MainActor
    private func openSwitchScreenWithDisabledCard() -> XCUIApplication {
        let app = launchInLightTheme(arguments: [LaunchArgument.notificationsDenied] + largestFontLaunchArguments)
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        app.addReminderFromSwitchScreen()
        XCTAssertTrue(app.notificationsDisabledCard.waitForExistence(timeout: uiTimeout), "Немає картки «вимкнено» на екрані перемикача")
        return app
    }

    /// Найбільший шрифт, з дозволом: екран перемикача з першим правилом (за замовчуванням — повтор кожні 10 хв),
    /// під правилами — разова підказка про кнопки сповіщення.
    @MainActor
    private func openSwitchScreenWithActionsHint() -> XCUIApplication {
        let app = launchInLightTheme(arguments: [LaunchArgument.notificationsAllowed] + largestFontLaunchArguments)
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        app.addReminderFromSwitchScreen()
        XCTAssertTrue(app.notificationActionsHintCard.waitForExistence(timeout: uiTimeout), "Немає підказки про кнопки після першого правила")
        return app
    }

    // MARK: - Перевірки

    /// Пігулка `CardPillLabel` («Відкрити Параметри», «Зрозуміло»): світлий текст `.subheadline.weight(.semibold)`
    /// на темній пігулці. Знімок обрізається всередину пігулки (поля тексту — 16 pt по боках і 8 pt зверху й знизу,
    /// заокруглення 22 pt), щоб тло екрана довкола неї не плуталося зі світлим текстом.
    @MainActor
    private func expectWholeWords(ofPill button: XCUIElement, what: String, below top: CGFloat, in app: XCUIApplication,
                                  file: StaticString = #filePath, line: UInt = #line) throws {
        try expectWholeWords(of: button, style: .subheadline, weight: .semibold, what: what, below: top, in: app,
                             crop: CGSize(width: 12, height: 6), isText: WholeWords.isLightTextPixel, file: file, line: line)
    }

    /// Текст елемента (мітка — як на екрані, з нерозривними пробілами) — цілими словами за якогось одного кегля
    /// стилю `style` з накресленням `weight` (див. опис класу). Елемент, що вміщається у видиму частину (від `top`
    /// до низу вікна без 40 pt смужки «додому»), показується повністю й перевіряється одним знімком; вищий —
    /// частинами під час прокрутки: кожна видима частина — суцільний відрізок слів, перша — від початку тексту,
    /// остання — до кінця. `crop` — скільки пунктів відрізати від рамки елемента з кожного боку.
    @MainActor
    private func expectWholeWords(of element: XCUIElement, style: UIFont.TextStyle, weight: UIFont.Weight, what: String,
                                  below top: CGFloat, in app: XCUIApplication, crop: CGSize = .zero,
                                  isText: @escaping (ScreenshotBitmap.RGB) -> Bool = WholeWords.isTextPixel,
                                  file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertTrue(element.waitForExistence(timeout: uiTimeout), "\(what): немає елемента «\(element.identifier)»", file: file, line: line)
        settle(element, file: file, line: line)
        let text = element.label
        XCTAssertFalse(LargestFont.words(in: text).isEmpty, "\(what): порожня мітка", file: file, line: line)
        let parts = try captureParts(of: element, what: what, below: top, in: app, crop: crop, file: file, line: line)

        let largest = UIFont.preferredFont(forTextStyle: style,
                                           compatibleWith: UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)).pointSize
        let regular = UIFont.preferredFont(forTextStyle: style,
                                           compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)).pointSize
        func words(_ size: CGFloat) -> [WholeWords.Word] {
            LargestFont.words(in: text).map { WholeWords.Word(text: $0, font: UIFont.systemFont(ofSize: size, weight: weight)) }
        }
        for size in stride(from: largest, through: regular, by: -0.5) {
            let all = parts.allSatisfy {
                WholeWords.match($0.bitmap, words: words(size), startsAtTop: $0.startsAtTop, endsAtBottom: $0.endsAtBottom, isText: isText).matched
            }
            if all { return }
        }
        let details = parts.enumerated().map { index, part in
            "частина \(index + 1): " + WholeWords.match(part.bitmap, words: words(largest), startsAtTop: part.startsAtTop,
                                                        endsAtBottom: part.endsAtBottom, isText: isText).details
        }.joined(separator: " | ")
        XCTFail("\(what) «\(plainText(text))»: текст не цілими словами за жодного кегля від \(largest) до \(regular) pt — порване слово, перенос з дефісом чи трикрапка. Для \(largest) pt: \(details)",
                file: file, line: line)
    }

    private struct Part {
        let bitmap: ScreenshotBitmap
        let startsAtTop: Bool
        let endsAtBottom: Bool
    }

    /// Знімки тексту елемента: один повний, якщо елемент уміщається у видиму частину, інакше — видимі частини
    /// під час прокрутки (повільні жести з утриманням пальця, третина видимої висоти, по правому полю екрана).
    @MainActor
    private func captureParts(of element: XCUIElement, what: String, below top: CGFloat, in app: XCUIApplication,
                              crop: CGSize, file: StaticString, line: UInt) throws -> [Part] {
        let window = app.windows.element(boundBy: 0)
        let screen = window.frame
        let bottom = screen.maxY - 40
        let area = CGRect(x: screen.minX, y: top, width: screen.width, height: bottom - top)
        func snapshot(_ name: String, visible: CGRect) throws -> ScreenshotBitmap {
            let screenshot = app.screenshot()
            attach(screenshot, named: name)
            return try XCTUnwrap(ScreenshotBitmap(screenshot, pointWidth: screen.width)?.cropped(to: visible),
                                 "\(what): не вдалося прочитати знімок екрана", file: file, line: line)
        }
        if element.frame.height - 2 * crop.height <= area.height {
            revealWithoutMomentum(element, below: top, in: app, file: file, line: line)
            let rect = element.frame.insetBy(dx: crop.width, dy: crop.height)
            return [Part(bitmap: try snapshot(what, visible: rect), startsAtTop: true, endsAtBottom: true)]
        }

        let origin = window.coordinate(withNormalizedOffset: .zero)
        let x = screen.maxX - 8
        func drag(_ distance: CGFloat) {
            let startY = distance < 0 ? bottom - 12 : top + 12
            let start = origin.withOffset(CGVector(dx: x, dy: startY))
            start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance)),
                        withVelocity: .slow, thenHoldForDuration: 0.5)
            settle(element, file: file, line: line)
        }
        // Верх тексту — у видиму частину.
        for _ in 0..<16 {
            let frame = element.frame.insetBy(dx: crop.width, dy: crop.height)
            if frame.minY >= top, frame.minY <= top + area.height / 3 { break }
            drag(max(min(top + area.height / 6 - frame.minY, area.height - 24), -(area.height - 24)))
        }
        var parts: [Part] = []
        for step in 0..<24 {
            let frame = element.frame.insetBy(dx: crop.width, dy: crop.height)
            let visible = frame.intersection(area)
            let startsAtTop = frame.minY >= top - 0.5
            let endsAtBottom = frame.maxY <= bottom + 0.5
            if !visible.isEmpty {
                parts.append(Part(bitmap: try snapshot("\(what) — частина \(step + 1)", visible: visible),
                                  startsAtTop: startsAtTop, endsAtBottom: endsAtBottom))
            }
            if endsAtBottom { break }
            drag(-area.height / 3)
        }
        XCTAssertTrue(parts.first?.startsAtTop == true, "\(what): не видно початку тексту", file: file, line: line)
        XCTAssertTrue(parts.last?.endsAtBottom == true, "\(what): не вдалося докрутити до кінця тексту", file: file, line: line)
        return parts
    }
}
