import UIKit
import XCTest

/// Цілі слова на великих розмірах шрифту (знахідки рецензії й знімків 2026-12-09, BACKLOG «Порожній головний
/// екран на найбільшому шрифті»):
/// - дата над заголовком над списком обрізана трикрапкою («СЕРЕДА, 9…» на iPhone SE, 375 pt);
/// - у рядках списку назва й стан рвуться з дефісом («Уві-/мкнено сього-/дні о 14:45», «Ще не переми-/кали»)
///   на XXXL і навіть на accessibility1;
/// - на найвужчому екрані (375 pt) найдовші слова порожнього екрана й дати вміщаються з запасом у кілька пунктів.
///
/// Цілі слова перевіряються пікселями (`WholeWords`): ширини «слів» на знімку мають збігатися зі словами тексту,
/// намальованими тестом тим самим шрифтом, — так видно й перенос з дефісом, і розрив без дефіса, і трикрапку.
/// Тести — у світлій темі. Проганяти на «iPhone 17e» і «iPhone SE narrow» (375 pt).
///
/// Обмеження: дата — сьогоднішня (застосунок бере «зараз» із системного годинника, підставити дату нема як), тож
/// найширші слова дати («ПОНЕДІЛОК,», «ЛИСТОПАДА») перевіряє розрахунок `testDateWordsFitNarrowestScreen`.
final class LargeTextWholeWordsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Дата над заголовком

    /// Порожній екран, найбільший шрифт: дата цілими словами, без трикрапки й переносів.
    @MainActor
    func testDateOnEmptyScreenIsWholeWords() throws {
        let app = launchInLightTheme(arguments: largestFontLaunchArguments)
        XCTAssertTrue(app.switches[AccessibilityID.emptyStateToggle].waitForExistence(timeout: uiTimeout), "Не показано порожній екран")

        expectDateIsWholeWords(in: app, what: "Дата на порожньому екрані")
    }

    /// Над списком, найбільший шрифт: дата цілими словами, без трикрапки («СЕРЕДА, 9…») і переносів.
    @MainActor
    func testDateAboveListIsWholeWords() throws {
        let app = launchInLightTheme(arguments: largestFontLaunchArguments)
        app.addSwitch(named: "Газ")

        expectDateIsWholeWords(in: app, what: "Дата над списком")
    }

    /// Розрахунок: найширші слова дати (усі дні тижня й місяці, великими літерами, `capsStyle` на найбільшому
    /// розмірі) уміщаються в стовпчик ліворуч від «+» на найвужчому екрані: 375 − 2·20 (поля) − 44 («+») − 8
    /// (проміжок) = 283 pt.
    func testDateWordsFitNarrowestScreen() throws {
        let available = LargestFont.narrowestScreenWidth - 2 * LargestFont.headerSideInset
            - LargestFont.plusCircleSize - LargestFont.titlePlusSpacing
        let font = LargestFont.caps()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2028, month: 1, day: 1)))
        let style = Date.FormatStyle(locale: Locale(identifier: "uk_UA"), calendar: calendar, timeZone: calendar.timeZone)
            .weekday(.wide).day().month(.wide)
        let words = Set((0..<366).flatMap { offset -> [String] in
            let date = calendar.date(byAdding: .day, value: offset, to: start)!
            return LargestFont.words(in: plainText(date.formatted(style)).uppercased(with: Locale(identifier: "uk_UA")))
        })
        let widths = words.map { ($0, LargestFont.width(of: $0, font: font, kern: LargestFont.capsTracking)) }
            .sorted { $0.1 > $1.1 }
        let tooWide = widths.filter { $0.1 > available }
        XCTAssertTrue(tooWide.isEmpty,
                      "На 375 pt слова дати не вміщаються в \(available) pt: \(tooWide.map { "\($0.0) \($0.1) pt" }.joined(separator: ", ")) (найширші: \(widths.prefix(4).map { "\($0.0) \($0.1)" }))")
    }

    // MARK: - Рядки списку

    /// accessibility1: у рядках списку назва й стан («Ще не перемикали», «Увімкнено сьогодні о 14:45») —
    /// цілими словами, без переносів з дефісом.
    @MainActor
    func testListRowsAreWholeWordsAtAccessibility1() throws {
        try expectListRowsAreWholeWords(arguments: accessibility1LaunchArguments, category: .accessibilityMedium, size: "accessibility1")
    }

    /// Найбільший шрифт: те саме.
    @MainActor
    func testListRowsAreWholeWordsAtLargestFont() throws {
        try expectListRowsAreWholeWords(arguments: largestFontLaunchArguments, category: .accessibilityExtraExtraExtraLarge, size: "XXXL")
    }

    // MARK: - Порожній екран

    /// Найбільший шрифт: опис порожнього стану цілими словами — без переносів з дефісом і розривів. Опис вищий
    /// за екран, тож перевіряється частинами під час прокрутки: кожна видима частина — суцільний відрізок слів,
    /// перша — від початку опису, остання — до кінця.
    @MainActor
    func testEmptyScreenMessageIsWholeWordsOnScreen() throws {
        let app = launchInLightTheme(arguments: largestFontLaunchArguments)
        let message = app.staticTexts[AccessibilityID.emptyStateMessage]
        XCTAssertTrue(message.waitForExistence(timeout: uiTimeout),
                      "Немає опису порожнього стану з ідентифікатором «\(AccessibilityID.emptyStateMessage)»")
        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: uiTimeout), "Порожній екран не прокручується (немає ScrollView)")
        let words = LargestFont.words(in: message.label).map { WholeWords.Word(text: $0, font: LargestFont.subheadline) }
        try expectWholeWordsWhileScrolling(message, words: words, what: "Опис порожнього стану",
                                           visibleArea: { scroll.frame }, in: app)
    }

    /// Розрахунок: на найвужчому екрані (375 pt) найширші слова порожнього стану вміщаються з полями, які зараз
    /// у коді на розмірах доступності: бокові поля 20 pt; у пігулці «Додати перемикач» ще й поля тексту по 28 pt.
    /// Запас — лише кілька пунктів, тож зміна полів чи шрифтів має пройти цю перевірку.
    func testEmptyScreenWordsFitNarrowestScreen() throws {
        let available = LargestFont.narrowestScreenWidth - 2 * emptyStateSideInset
        let texts: [(text: String, font: UIFont, padding: CGFloat, what: String)] = [
            ("Поки що жодного перемикача", LargestFont.title2Bold, 0, "«Поки що жодного перемикача» (title2.bold)"),
            ("Додайте перший — наприклад, «Полила квіти» чи «Двері зачинені». Застосунок запам'ятає, коли ви його перемкнули.",
             LargestFont.subheadline, 0, "Опис (subheadline)"),
            ("Додати перемикач", LargestFont.headline, 2 * pillTextInset, "Текст пігулки (headline) з полями 2·\(pillTextInset)")
        ]
        for item in texts {
            let widest = LargestFont.widestWord(in: item.text, font: item.font)
            XCTAssertLessThanOrEqual(widest.width + item.padding, available,
                                     "\(item.what): слово «\(widest.word)» (\(widest.width) pt + \(item.padding)) не вміщається в \(available) pt на 375 pt")
        }
    }

    /// Бокові поля порожнього стану на розмірах доступності й поля тексту в пігулці — як зараз у `ContentView`.
    private let emptyStateSideInset: CGFloat = 20
    private let pillTextInset: CGFloat = 28

    // MARK: - Перевірки

    /// Дата над заголовком: напис `mainDate` (у мітці — звичайним регістром; на екрані — великими літерами,
    /// `capsStyle`) цілими словами.
    @MainActor
    private func expectDateIsWholeWords(in app: XCUIApplication, what: String,
                                        file: StaticString = #filePath, line: UInt = #line) {
        let date = app.staticTexts[AccessibilityID.mainDate]
        XCTAssertTrue(date.waitForExistence(timeout: uiTimeout),
                      "Немає дати над заголовком з ідентифікатором «\(AccessibilityID.mainDate)»", file: file, line: line)
        settle(date, file: file, line: line)
        let screen = app.windows.element(boundBy: 0).frame
        XCTAssertTrue(screen.contains(date.frame), "\(what) виходить за межі екрана: \(date.frame)", file: file, line: line)
        let text = plainText(date.label).uppercased(with: Locale(identifier: "uk_UA"))
        let words = LargestFont.words(in: text).map { WholeWords.Word(text: $0, font: LargestFont.caps(), kern: LargestFont.capsTracking) }
        let screenshot = date.screenshot()
        attach(screenshot, named: what)
        guard let bitmap = ScreenshotBitmap(screenshot, pointWidth: date.frame.width) else {
            XCTFail("Не вдалося прочитати знімок: \(what)", file: file, line: line)
            return
        }
        expectWholeWordsOnScreenshot(bitmap, words: words, what: "\(what) «\(text)»", file: file, line: line)
    }

    /// Два перемикачі (значок «Вогонь» — кольоровий, темний відтінок бурштину, тож не плутається з текстом; колір бурштиновий): «Газ на кухні»
    /// ніколи не перемикали («Ще не перемикали»), «Двері зачинені» увімкнено («Увімкнено сьогодні о …»). У кожному
    /// рядку списку назва (`.headline`) і стан (`.footnote.weight(.medium)`, цифри однакової ширини) — цілими словами.
    @MainActor
    private func expectListRowsAreWholeWords(arguments: [String], category: UIContentSizeCategory, size: String,
                                             file: StaticString = #filePath, line: UInt = #line) throws {
        let app = launchInLightTheme(arguments: arguments)
        let never = "Газ на кухні"
        let on = "Двері зачинені"
        for name in [never, on] {
            app.addSwitch(named: name, file: file, line: line)
            app.openSwitch(named: name, file: file, line: line)
            selectIcon("flame", onSwitchScreenOf: app, file: file, line: line)
            selectTone("amber", onSwitchScreenOf: app, file: file, line: line)
            app.goBackToList(file: file, line: line)
        }
        let toggle = app.row(named: on).switches[AccessibilityID.switchRowToggle]
        XCTAssertTrue(toggle.waitForExistence(timeout: uiTimeout), "Немає перемикача в рядку «\(on)»", file: file, line: line)
        let list = app.collectionViews.firstMatch
        // На великому шрифті другий рядок буває нижче краю екрана.
        reveal(toggle, below: list.exists ? list.frame.minY : 0, in: app, file: file, line: line)
        toggle.tap()
        XCTAssertTrue(waitForValue("1", of: toggle), "Перемикач у рядку «\(on)» не увімкнувся", file: file, line: line)

        let nameFont = LargestFont.font(.headline, weight: .semibold, category: category)
        let statusFont = LargestFont.font(.footnote, weight: .medium, category: category, monospacedDigits: true)
        let window = app.windows.element(boundBy: 0)
        for (name, statusStart) in [(on, "Увімкнено"), (never, "Ще не перемикали")] {
            let button = app.row(named: name).buttons[AccessibilityID.switchRowOpenButton]
            // Рядок за краєм списку зникає з дерева доступності — тоді прокрутити до початку списку. Жест — у межах
            // рамки самого списку (нерухома шапка над ним на найбільшому шрифті займає пів екрана), по правому полю.
            for _ in 0..<6 where !button.waitForExistence(timeout: 2) {
                let area = list.frame
                let start = window.coordinate(withNormalizedOffset: .zero)
                    .withOffset(CGVector(dx: window.frame.maxX - 8, dy: area.minY + area.height * 0.2))
                start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: area.height * 0.5)),
                            withVelocity: .default, thenHoldForDuration: 0.05)
            }
            XCTAssertTrue(button.waitForExistence(timeout: uiTimeout), "Немає рядка «\(name)»", file: file, line: line)
            let label = plainText(button.label)
            let range = try XCTUnwrap(label.range(of: statusStart), "У мітці рядка «\(label)» немає стану «\(statusStart)…»",
                                      file: file, line: line)
            let status = String(label[range.lowerBound...])
            let words = LargestFont.words(in: name).map { WholeWords.Word(text: $0, font: nameFont) }
                + LargestFont.words(in: status).map { WholeWords.Word(text: $0, font: statusFont) }
            // На найбільшому шрифті рядок буває вищий за видиму частину списку — перевіряється частинами.
            try expectWholeWordsWhileScrolling(button, words: words, what: "Рядок списку «\(name)» · «\(status)» (\(size))",
                                               visibleArea: { list.frame }, in: app, file: file, line: line)
        }
    }
}
