import UIKit
import XCTest

/// Вікно «Новий перемикач» на розмірах доступності (етап 3, гілка 3, варіант 5Б; BACKLOG.md — «Погоджено 2026-12-11»):
/// - без розділу «Вигляд у списку» (картки-зразка): на великому шрифті вона ламалася й займала пів екрана; розділ
///   «Нагадування» — останній;
/// - «Додати нагадування» — цілими словами на найвужчому iPhone з найбільшим шрифтом, і у вікні «Новий перемикач»,
///   і на екрані перемикача (знахідка tester 2026-12-11: «нагадува-/ння» на «iPhone SE narrow» з accessibility XXXL).
///
/// Цілі слова — пікселями (`WholeWords`, як у `NotificationCardsWholeWordsUITests`): ширини «слів» на знімку кнопки
/// мають збігатися зі словами «Додати» і «нагадування», намальованими тестом шрифтом `.body.weight(.medium)` якогось
/// одного кегля від найбільшого (accessibility XXXL) до звичайного (large). Плюс перед текстом (у рядку тексту чи
/// окремою колонкою) — один зайвий шматок на початку, його тест пропускає. Порване слово дає зайві шматки.
///
/// Тести — у світлій темі. Проганяти на «iPhone SE narrow» (375 pt); на ширших екранах вони теж мають проходити.
final class AddSwitchRemindersLargeTextUITests: XCTestCase {
    private let switchName = "Газ горить"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - «Вигляд у списку»

    /// Найбільший шрифт: у вікні «Новий перемикач» розділ «Нагадування» є, а розділу «Вигляд у списку» немає.
    @MainActor
    func testNoPreviewSectionAtLargestFont() throws {
        let app = launchInLightTheme(arguments: largestFontLaunchArguments)
        expectNoPreviewSection(in: app)
    }

    /// Найменший із розмірів доступності (accessibility M) — теж без «Вигляд у списку».
    @MainActor
    func testNoPreviewSectionAtSmallestAccessibilityFont() throws {
        let app = launchInLightTheme(arguments: accessibility1LaunchArguments)
        expectNoPreviewSection(in: app)
    }

    // MARK: - «Додати нагадування» цілими словами

    /// Найбільший шрифт, вікно «Новий перемикач»: «Додати нагадування» — цілими словами.
    @MainActor
    func testAddReminderButtonIsWholeWordsInAddScreen() throws {
        let app = launchInLightTheme(arguments: largestFontLaunchArguments)
        app.openAddSwitchScreen()
        try expectAddReminderButtonWholeWords(what: "«Додати нагадування» у вікні «Новий перемикач»",
                                              below: app.addSwitchSheetTop, in: app)
    }

    /// Найбільший шрифт, екран перемикача: «Додати нагадування» — цілими словами.
    @MainActor
    func testAddReminderButtonIsWholeWordsOnSwitchScreen() throws {
        let app = launchInLightTheme(arguments: largestFontLaunchArguments)
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        try expectAddReminderButtonWholeWords(what: "«Додати нагадування» на екрані перемикача",
                                              below: switchScreenTop(in: app), in: app)
    }

    // MARK: - Перевірки

    @MainActor
    private func expectNoPreviewSection(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        app.openAddSwitchScreen(file: file, line: line)
        XCTAssertFalse(app.anyElement(AccessibilityID.addSwitchPreview).exists,
                       "На розмірах доступності є розділ «Вигляд у списку»", file: file, line: line)
        let title = app.descendants(matching: .any).matching(NSPredicate(format: "label ==[c] %@", "Вигляд у списку")).firstMatch
        XCTAssertFalse(title.exists, "На розмірах доступності є заголовок «Вигляд у списку»", file: file, line: line)
        XCTAssertTrue(app.buttons[AccessibilityID.addReminderButton].waitForExistence(timeout: uiTimeout),
                      "У вікні «Новий перемикач» немає розділу «Нагадування»", file: file, line: line)
    }

    /// Кнопка «Додати нагадування» (`addReminderButton`) показується повністю (без інерції прокрутки) і знімається;
    /// у межах кнопки — текст «Додати нагадування» цілими словами за якогось одного кегля (див. опис класу).
    @MainActor
    private func expectAddReminderButtonWholeWords(what: String, below top: CGFloat, in app: XCUIApplication,
                                                   file: StaticString = #filePath, line: UInt = #line) throws {
        let button = app.buttons[AccessibilityID.addReminderButton]
        XCTAssertTrue(button.waitForExistence(timeout: uiTimeout), "\(what): немає кнопки", file: file, line: line)
        XCTAssertEqual(plainText(button.label), "Додати нагадування", file: file, line: line)
        revealWithoutMomentum(button, below: top, in: app, file: file, line: line)

        let window = app.windows.element(boundBy: 0)
        let screenshot = app.screenshot()
        attach(screenshot, named: what)
        // Усередину від країв кнопки: заокруглення картки й лінії між рядками не плутаються з текстом.
        let bitmap = try XCTUnwrap(ScreenshotBitmap(screenshot, pointWidth: window.frame.width)?
                                       .cropped(to: button.frame.insetBy(dx: 6, dy: 4)),
                                   "\(what): не вдалося прочитати знімок екрана", file: file, line: line)

        let text = "Додати нагадування"
        let largest = UIFont.preferredFont(forTextStyle: .body,
                                           compatibleWith: UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)).pointSize
        let regular = UIFont.preferredFont(forTextStyle: .body,
                                           compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)).pointSize
        func words(_ size: CGFloat) -> [WholeWords.Word] {
            LargestFont.words(in: text).map { WholeWords.Word(text: $0, font: UIFont.systemFont(ofSize: size, weight: .medium)) }
        }
        var details = ""
        for size in stride(from: largest, through: regular, by: -0.5) {
            let words = words(size)
            let lines = bitmap.wordPieces(em: WholeWords.em(of: words), dropEdgeLines: false)
            let found = lines.flatMap { $0 }
            let expected = WholeWords.expected(words, scale: bitmap.scale)
            // Плюс перед текстом — один зайвий шматок на початку.
            let withoutPlus = found.count == expected.count + 1 ? Array(found.dropFirst()) : found
            if withoutPlus.count == expected.count, WholeWords.matches(withoutPlus, expected, at: 0) { return }
            if size == largest {
                details = "На екрані (ширини шматків по рядках, pt): \(WholeWords.describe(lines)); очікувані слова: \(WholeWords.describe(expected))"
            }
        }
        XCTFail("\(what): текст не цілими словами за жодного кегля від \(largest) до \(regular) pt — порване слово, перенос з дефісом чи трикрапка. Для \(largest) pt: \(details)",
                file: file, line: line)
    }
}
