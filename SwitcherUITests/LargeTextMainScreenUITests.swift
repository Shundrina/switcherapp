import UIKit
import XCTest

/// Головний екран і рядки історії на найбільшому шрифті (accessibility XXXL). Стара вада (BACKLOG, «Порожній
/// головний екран на найбільшому шрифті»): заголовок рвався «Перемика / чі», «+» вилазив за кружечок, тексти
/// порожнього екрана й кнопки обрізалися трикрапкою, текст кнопки вилазив за пігулку, порожній екран не
/// прокручувався, а рядки історії рвали слова й час: «Увімк / нено», «23:5 / 3».
///
/// Вимоги: жодне слово не рветься посередині й не обрізається; «+» повністю всередині кружечка; кнопка
/// «Додати перемикач» росте з текстом; порожній екран прокручується до цієї кнопки. Шрифти — ті самі стилі
/// тексту на повному розмірі (без зменшення), як на звичайному шрифті, крім заголовка «Перемикачі»: його
/// розмір обмежено (`LargestFont.titleLimit`, рішення 2026-12-09), а «+» лишається в одному рядку з ним.
///
/// Як перевіряється (мітка доступності — завжди повний текст, тож лише з неї обрізання не видно):
/// - тексти — розмірами: ширина напису не менша за найширше слово (на найбільшому розмірі стилю), а висота —
///   не менша, ніж треба текстові, перенесеному між словами по ширині напису (`LargestFont`);
/// - «+» і рядки історії — пікселями знімка елемента (`ScreenshotBitmap`), у світлій темі.
final class LargeTextMainScreenUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Порожній головний екран

    /// Заголовок «Перемикачі» — ціле слово в один рядок, не порване й не обрізане, шрифтом не меншим за межу
    /// `accessibility2`; «+» — у тому самому рядку праворуч, обидва в межах екрана.
    @MainActor
    func testEmptyScreenTitleIsWholeWord() throws {
        let app = launchWithLargestFont()
        let title = mainTitle(in: app)

        expectTitleRow(title, plus: app.addSwitchButton, what: "Заголовок «Перемикачі» на порожньому екрані", in: app)
    }

    /// «+» у заголовку порожнього екрана — повністю всередині свого кружечка.
    @MainActor
    func testEmptyScreenPlusStaysInsideCircle() throws {
        let app = launchWithLargestFont()
        _ = mainTitle(in: app)

        expectPlusInsideCircle(app.addSwitchButton, what: "«+» на порожньому екрані")
    }

    /// «Поки що жодного перемикача» й опис під ним — цілими словами, без трикрапки; заголовок ще й пікселями
    /// (`WholeWords`) — без переносів з дефісом.
    @MainActor
    func testEmptyScreenTextsAreWholeWords() throws {
        let app = launchWithLargestFont()
        _ = mainTitle(in: app)

        let heading = app.staticTexts[AccessibilityID.emptyStateTitle]
        XCTAssertTrue(heading.waitForExistence(timeout: uiTimeout),
                      "Немає напису «Поки що жодного перемикача» з ідентифікатором «\(AccessibilityID.emptyStateTitle)»")
        expectWholeWords(heading, font: LargestFont.title2Bold, what: "«Поки що жодного перемикача»", in: app)
        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: uiTimeout), "Порожній екран не прокручується (немає ScrollView)")
        try expectWholeWordsWhileScrolling(heading, words: LargestFont.words(in: heading.label).map { WholeWords.Word(text: $0, font: LargestFont.title2Bold) },
                                           what: "«Поки що жодного перемикача»", visibleArea: { scroll.frame }, in: app)

        let message = app.staticTexts[AccessibilityID.emptyStateMessage]
        XCTAssertTrue(message.waitForExistence(timeout: uiTimeout),
                      "Немає опису порожнього стану з ідентифікатором «\(AccessibilityID.emptyStateMessage)»")
        expectWholeWords(message, font: LargestFont.subheadline, what: "Опис порожнього стану", in: app)
    }

    /// Кнопка «Додати перемикач» росте з текстом: текст цілими словами вміщається в пігулку, без переносів
    /// з дефісом (пікселями: світлий текст на темній пігулці, тло екрана довкола неї замасковано).
    @MainActor
    func testEmptyScreenAddButtonGrowsWithText() throws {
        let app = launchWithLargestFont()
        _ = mainTitle(in: app)
        let button = emptyStateAddButton(in: app)

        let frame = button.frame
        let screen = app.windows.element(boundBy: 0).frame
        let text = plainText(button.label)
        let font = LargestFont.headline
        // Текст не може займати всю ширину пігулки: заокруглені краї, хоча б по 8 pt з кожного боку.
        let textWidth = frame.width - 16
        let widest = LargestFont.widestWord(in: text, font: font)
        let needed = LargestFont.wrappedHeight(of: text, font: font, width: textWidth)

        XCTAssertGreaterThanOrEqual(frame.minX, screen.minX - layoutTolerance, "Кнопка «\(text)» виходить за лівий край екрана: \(frame)")
        XCTAssertLessThanOrEqual(frame.maxX, screen.maxX + layoutTolerance, "Кнопка «\(text)» виходить за правий край екрана: \(frame)")
        XCTAssertLessThanOrEqual(widest.width, textWidth,
                                 "Слово «\(widest.word)» (\(widest.width) pt) не вміщається в кнопку \(frame) — рветься чи обрізане")
        XCTAssertGreaterThanOrEqual(frame.height, needed - 1,
                                    "Кнопка «\(text)» нижча (\(frame.height) pt), ніж текст на найбільшому шрифті (\(needed) pt) — текст вилазить за пігулку чи обрізаний")

        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: uiTimeout), "Порожній екран не прокручується (немає ScrollView)")
        reveal(button, below: scroll.frame.minY, in: app)
        let screenshot = button.screenshot()
        attach(screenshot, named: "add-button")
        let bitmap = try XCTUnwrap(ScreenshotBitmap(screenshot, pointWidth: button.frame.width), "Не вдалося прочитати знімок кнопки")
        expectWholeWordsOnScreenshot(bitmap.maskedOutsideCapsule(fill: ScreenshotBitmap.RGB(r: 0, g: 0, b: 0)),
                                     words: LargestFont.words(in: text).map { WholeWords.Word(text: $0, font: font) },
                                     what: "Текст кнопки «\(text)»", isText: WholeWords.isLightTextPixel)
    }

    /// Порожній екран прокручується: свайп угору зсуває вміст, і до кнопки «Додати перемикач» можна дістатися
    /// й натиснути її — відкривається екран додавання.
    @MainActor
    func testEmptyScreenScrollsToAddButton() throws {
        let app = launchWithLargestFont()
        let toggle = app.switches[AccessibilityID.emptyStateToggle]
        XCTAssertTrue(toggle.waitForExistence(timeout: uiTimeout), "Немає картинки-перемикача порожнього стану")
        settle(toggle)
        let before = toggle.frame.minY

        dragContentUp(in: app)
        settle(toggle)
        XCTAssertLessThan(toggle.frame.minY, before - 20,
                          "Свайп угору не прокрутив порожній екран (картинка-перемикач не зрушила: y \(before) → \(toggle.frame.minY))")

        let button = emptyStateAddButton(in: app)
        let window = app.windows.element(boundBy: 0)
        for _ in 0..<10 where !(button.isHittable && button.frame.maxY <= window.frame.maxY) {
            dragContentUp(in: app)
            settle(button)
        }
        XCTAssertTrue(button.isHittable, "Кнопку «Додати перемикач» не видно навіть після прокрутки")
        XCTAssertLessThanOrEqual(button.frame.maxY, window.frame.maxY,
                                 "Кнопка «Додати перемикач» лишається обрізаною знизу екрана навіть після прокрутки: \(button.frame)")

        button.tap()
        XCTAssertTrue(app.addSwitchNameField.waitForExistence(timeout: uiTimeout),
                      "Натискання на «Додати перемикач» не відкрило екран додавання")
    }

    // MARK: - Головний екран зі списком

    /// Зі списком: заголовок «Перемикачі» — ціле слово в один рядок (шрифт не менший за межу `accessibility2`),
    /// «+» — у тому самому рядку й усередині кружечка.
    @MainActor
    func testListHeaderTitleAndPlusFit() throws {
        let app = launchWithLargestFont()
        app.addSwitch(named: "Газ горить")
        let title = mainTitle(in: app)

        expectTitleRow(title, plus: app.addSwitchButton, what: "Заголовок «Перемикачі» над списком", in: app)
        expectPlusInsideCircle(app.addSwitchButton, what: "«+» над списком")
    }

    // MARK: - Історія на екрані перемикача

    /// Рядки історії «Увімкнено» / «Вимкнено» з часом: кожне слово й час — в одному рядку тексту, не порвані;
    /// заголовок дня над ними («СЬОГОДНІ») — цілими словами.
    @MainActor
    func testHistoryRowsKeepWordsAndTimeWhole() throws {
        let app = launchWithLargestFont()
        let name = "Двері"
        let row = app.addSwitch(named: name)
        let toggle = row.switches[AccessibilityID.switchRowToggle]
        XCTAssertTrue(toggle.waitForExistence(timeout: uiTimeout), "Немає перемикача в рядку списку")
        toggle.tap()
        XCTAssertTrue(waitForValue("1", of: toggle), "Перемикач у рядку не увімкнувся")
        toggle.tap()
        XCTAssertTrue(waitForValue("0", of: toggle), "Перемикач у рядку не вимкнувся")

        app.openSwitch(named: name)
        // Колір — явно: кружечок-позначка «Увімкнено» залитий кольором перемикача, а аналіз пікселів нижче
        // розраховано на бурштиновий (не сірий і не синюватий, тож не плутається з текстом і часом).
        selectTone("amber", onSwitchScreenOf: app)
        let events = app.descendants(matching: .any).matching(identifier: AccessibilityID.historyEvent)
        XCTAssertTrue(waitForCondition { events.count == 2 }, "В історії не два записи (є \(events.count))")

        // Заголовок дня над записами («СЬОГОДНІ», `capsStyle`) — цілими словами. Записи щойно зроблені, тож
        // це «Сьогодні» (або «Вчора», якщо тест перейшов через північ).
        let dayTitle = app.staticTexts.matching(NSPredicate(format: "label IN %@", ["Сьогодні", "Вчора"])).firstMatch
        XCTAssertTrue(dayTitle.waitForExistence(timeout: uiTimeout), "Немає заголовка дня над записами історії")
        reveal(dayTitle, below: switchScreenTop(in: app), in: app)
        let dayText = plainText(dayTitle.label).uppercased(with: Locale(identifier: "uk_UA"))
        let dayShot = dayTitle.screenshot()
        attach(dayShot, named: "history-day-title")
        let dayBitmap = try XCTUnwrap(ScreenshotBitmap(dayShot, pointWidth: dayTitle.frame.width), "Не вдалося прочитати знімок заголовка дня")
        expectWholeWordsOnScreenshot(dayBitmap,
                                     words: LargestFont.words(in: dayText).map { WholeWords.Word(text: $0, font: LargestFont.caps(), kern: LargestFont.capsTracking) },
                                     what: "Заголовок дня в історії «\(dayText)»")

        for index in 0..<2 {
            let event = events.element(boundBy: index)
            reveal(event, below: switchScreenTop(in: app), in: app)
            settle(event)
            let label = plainText(event.label)
            let state = label.hasPrefix("Увімкнено") ? "Увімкнено" : "Вимкнено"
            XCTAssertGreaterThanOrEqual(event.frame.height, LargestFont.bodyMedium.lineHeight * 0.9,
                                        "Рядок історії «\(label)» нижчий за рядок тексту найбільшого шрифту — аргумент запуску не подіяв?")

            let screenshot = event.screenshot()
            attach(screenshot, named: "history-row-\(index + 1)")
            let bitmap = try XCTUnwrap(ScreenshotBitmap(screenshot, pointWidth: event.frame.width), "Не вдалося прочитати знімок рядка")
            // «Увімкнено» / «Вимкнено» — колір `Theme.ink` (майже чорний у світлій темі).
            let stateLines = bitmap.textLineCount(minExtent: 20) { $0.r < 75 && $0.g < 75 && $0.b < 75 }
            // Час — колір `Theme.muted` (сірий із синюватим відтінком, #5B616E); згладжені краї чорного тексту
            // теж сірі, але без синього відтінку.
            let timeLines = bitmap.textLineCount(minExtent: 0) {
                (60...125).contains($0.r) && $0.g >= $0.r && $0.b - $0.r >= 10 && $0.b <= 140
            }
            XCTAssertEqual(stateLines, 1, "«\(state)» у рядку історії «\(label)» займає \(stateLines) рядк. тексту — слово порване (див. знімок history-row-\(index + 1))")
            XCTAssertEqual(timeLines, 1, "Час у рядку історії «\(label)» займає \(timeLines) рядк. тексту — час порваний (див. знімок history-row-\(index + 1))")
        }
    }

    // MARK: - Перевірки

    /// Напис цілими словами: у межах екрана по ширині, найширше слово вміщається в ширину напису, а висота не
    /// менша, ніж треба текстові, перенесеному лише між словами (інакше частину обрізано трикрапкою).
    /// Ширина для переносу — з запасом 2 pt, висота — з запасом пів рядка: вимірювання тесту й SwiftUI можуть
    /// трохи розходитися, а обрізання забирає щонайменше рядок.
    @MainActor
    private func expectWholeWords(_ element: XCUIElement, font: UIFont, what: String, in app: XCUIApplication,
                                  file: StaticString = #filePath, line: UInt = #line) {
        settle(element, file: file, line: line)
        let frame = element.frame
        let screen = app.windows.element(boundBy: 0).frame
        let text = element.label
        let widest = LargestFont.widestWord(in: text, font: font)
        let needed = LargestFont.wrappedHeight(of: text, font: font, width: frame.width + 2)

        XCTAssertGreaterThanOrEqual(frame.minX, screen.minX - layoutTolerance, "\(what) виходить за лівий край екрана: \(frame)", file: file, line: line)
        XCTAssertLessThanOrEqual(frame.maxX, screen.maxX + layoutTolerance, "\(what) виходить за правий край екрана: \(frame)", file: file, line: line)
        XCTAssertLessThanOrEqual(widest.width, frame.width + 1,
                                 "\(what): слово «\(widest.word)» (\(widest.width) pt на найбільшому шрифті) ширше за напис (\(frame.width) pt) — порване чи обрізане",
                                 file: file, line: line)
        XCTAssertGreaterThanOrEqual(frame.height, needed - font.lineHeight / 2,
                                    "\(what): напис нижчий (\(frame.height) pt), ніж треба тексту цілими словами (\(needed) pt, рядок \(font.lineHeight) pt) — частину обрізано",
                                    file: file, line: line)
    }

    /// Рядок заголовка: «Перемикачі» — один рядок тексту цілим словом, шрифтом від межі `LargestFont.titleLimit`
    /// до найбільшого; «+» праворуч у тому самому рядку (рамки перетинаються по вертикалі, не перекриваються по
    /// горизонталі); обидва в межах екрана. Розмір шрифту визначається за висотою напису: висота одного рядка
    /// `.largeTitle.bold()` різна для кожного розміру (≈ 4,8 pt між сусідніми на розмірах доступності).
    @MainActor
    private func expectTitleRow(_ title: XCUIElement, plus: XCUIElement, what: String, in app: XCUIApplication,
                                file: StaticString = #filePath, line: UInt = #line) {
        // Сама межа: на 375 pt з полями 20 pt слово + проміжок + кружечок уміщаються, а на наступному розмірі — ні.
        let limitIndex = LargestFont.sizeCategories.firstIndex { $0.category == LargestFont.titleLimit }!
        func rowWidth(_ category: UIContentSizeCategory) -> CGFloat {
            LargestFont.widestWord(in: "Перемикачі", font: LargestFont.largeTitleBold(category)).width
                + LargestFont.titlePlusSpacing + LargestFont.plusCircleSize
        }
        let available = LargestFont.narrowestScreenWidth - 2 * LargestFont.headerSideInset
        XCTAssertLessThanOrEqual(rowWidth(LargestFont.titleLimit), available, "Межа заголовка не вміщається на 375 pt", file: file, line: line)
        XCTAssertGreaterThan(rowWidth(LargestFont.sizeCategories[limitIndex + 1].category), available,
                             "Межа заголовка не найбільша з тих, що вміщаються на 375 pt", file: file, line: line)

        XCTAssertTrue(plus.waitForExistence(timeout: uiTimeout), "Немає «+» у заголовку", file: file, line: line)
        settle(title, file: file, line: line)
        settle(plus, file: file, line: line)
        let titleFrame = title.frame
        let plusFrame = plus.frame
        let screen = app.windows.element(boundBy: 0).frame

        for (frame, name) in [(titleFrame, what), (plusFrame, "«+»")] {
            XCTAssertGreaterThanOrEqual(frame.minX, screen.minX - layoutTolerance, "\(name) виходить за лівий край екрана: \(frame)", file: file, line: line)
            XCTAssertLessThanOrEqual(frame.maxX, screen.maxX + layoutTolerance, "\(name) виходить за правий край екрана: \(frame)", file: file, line: line)
        }

        // Розмір шрифту, висота рядка якого найближча до висоти напису.
        let lineHeights = LargestFont.sizeCategories.map { LargestFont.largeTitleBold($0.category).lineHeight }
        let matchIndex = lineHeights.indices.min { abs(lineHeights[$0] - titleFrame.height) < abs(lineHeights[$1] - titleFrame.height) }!
        let match = LargestFont.sizeCategories[matchIndex]
        XCTAssertLessThanOrEqual(abs(lineHeights[matchIndex] - titleFrame.height), 2,
                                 "\(what) — не один рядок тексту: висота \(titleFrame.height) pt, а рядок `.largeTitle.bold()` — від \(lineHeights.first!) до \(lineHeights.last!) pt (порване слово?)",
                                 file: file, line: line)
        XCTAssertGreaterThanOrEqual(matchIndex, limitIndex,
                                    "\(what): шрифт зменшено надто сильно — \(match.name) (висота \(titleFrame.height) pt), а має бути не менше \(LargestFont.titleLimitName) (рядок \(lineHeights[limitIndex]) pt)",
                                    file: file, line: line)
        let word = LargestFont.widestWord(in: title.label, font: LargestFont.largeTitleBold(match.category))
        XCTAssertGreaterThanOrEqual(titleFrame.width, word.width - 1,
                                    "\(what): напис (\(titleFrame.width) pt) вужчий за слово «\(word.word)» на розмірі \(match.name) (\(word.width) pt) — обрізано трикрапкою",
                                    file: file, line: line)

        XCTAssertTrue(titleFrame.minY < plusFrame.maxY && plusFrame.minY < titleFrame.maxY,
                      "«+» не в одному рядку із заголовком: заголовок \(titleFrame), «+» \(plusFrame)", file: file, line: line)
        XCTAssertLessThanOrEqual(titleFrame.maxX, plusFrame.minX + layoutTolerance,
                                 "Заголовок налазить на «+»: заголовок \(titleFrame), «+» \(plusFrame)", file: file, line: line)
    }

    /// «+» повністю всередині кружечка (рамка кнопки — сам кружечок): уздовж обох рисок «+» біля краю кружечка
    /// (80–92 % радіуса від центру) — колір кружечка, а не «+». Колір кружечка береться по діагоналі (між
    /// рисками), колір «+» — у центрі.
    @MainActor
    private func expectPlusInsideCircle(_ button: XCUIElement, what: String,
                                        file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(button.waitForExistence(timeout: uiTimeout), "Немає: \(what)", file: file, line: line)
        settle(button, file: file, line: line)
        let screenshot = button.screenshot()
        attach(screenshot, named: what)
        guard let bitmap = ScreenshotBitmap(screenshot, pointWidth: button.frame.width) else {
            XCTFail("Не вдалося прочитати знімок: \(what)", file: file, line: line)
            return
        }
        let centerX = Double(bitmap.width) / 2
        let centerY = Double(bitmap.height) / 2
        let radius = Double(min(bitmap.width, bitmap.height)) / 2
        func color(_ dx: Double, _ dy: Double) -> ScreenshotBitmap.RGB {
            bitmap.color(x: Int(centerX + dx * radius), y: Int(centerY + dy * radius))
        }
        let diagonal = 0.55 / 2.squareRoot()
        let circle = color(diagonal, -diagonal)
        let plus = color(0, 0)
        XCTAssertGreaterThan(plus.distance(to: circle), 60,
                             "\(what): у центрі кнопки колір \(plus) майже як у кружечка \(circle) — «+» не видно чи рамка кнопки не кружечок",
                             file: file, line: line)

        var outside: [String] = []
        for (dx, dy, direction) in [(1.0, 0.0, "праворуч"), (-1.0, 0.0, "ліворуч"), (0.0, 1.0, "знизу"), (0.0, -1.0, "згори")] {
            for step in 0...6 {
                let fraction = 0.80 + Double(step) * 0.02
                let sample = color(dx * fraction, dy * fraction)
                if sample.distance(to: circle) > 60 {
                    outside.append("\(direction) на \(Int(fraction * 100)) % радіуса: \(sample)")
                    break
                }
            }
        }
        XCTAssertTrue(outside.isEmpty,
                      "\(what) доходить до краю кружечка чи виходить за нього (кружечок \(circle), «+» \(plus); рамка \(button.frame)): \(outside.joined(separator: "; "))",
                      file: file, line: line)
    }

    // MARK: - Кроки

    /// Найбільший шрифт, світла тема (кольори для аналізу пікселів), порожнє сховище, картинка-перемикач
    /// порожнього стану — як на першому запуску.
    @MainActor
    private func launchWithLargestFont() -> XCUIApplication {
        launchInLightTheme(arguments: largestFontLaunchArguments)
    }

    /// Заголовок «Перемикачі»; заодно перевіряє, що великий шрифт справді діє: заголовок не нижчий за рядок
    /// шрифту на межі `accessibility2` (на звичайних розмірах, навіть xxxLarge, рядок нижчий).
    @MainActor
    private func mainTitle(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let title = app.staticTexts[AccessibilityID.mainTitle]
        XCTAssertTrue(title.waitForExistence(timeout: uiTimeout),
                      "Немає заголовка «Перемикачі» з ідентифікатором «\(AccessibilityID.mainTitle)»", file: file, line: line)
        settle(title, file: file, line: line)
        XCTAssertGreaterThanOrEqual(title.frame.height, LargestFont.largeTitleBold(LargestFont.titleLimit).lineHeight - 2,
                                    "Заголовок нижчий за рядок шрифту на межі \(LargestFont.titleLimitName) (\(title.frame.height) pt) — аргумент запуску не подіяв чи шрифт зменшено",
                                    file: file, line: line)
        return title
    }

    @MainActor
    private func emptyStateAddButton(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let button = app.buttons[AccessibilityID.emptyStateAddButton]
        XCTAssertTrue(button.waitForExistence(timeout: uiTimeout),
                      "Немає кнопки «Додати перемикач» порожнього стану з ідентифікатором «\(AccessibilityID.emptyStateAddButton)»",
                      file: file, line: line)
        return button
    }

    /// Свайп угору по правому полю екрана (8 pt від краю) — поза кнопкою-пігулкою й картинкою-перемикачем.
    @MainActor
    private func dragContentUp(in app: XCUIApplication) {
        let window = app.windows.element(boundBy: 0)
        let x = window.frame.maxX - 8
        let origin = window.coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: x, dy: window.frame.height * 0.75))
        let end = origin.withOffset(CGVector(dx: x, dy: window.frame.height * 0.35))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .default, thenHoldForDuration: 0.05)
    }
}
