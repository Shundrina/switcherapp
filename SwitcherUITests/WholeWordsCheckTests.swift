import UIKit
import XCTest

/// Перевірка самої перевірки «цілими словами» (`WholeWords.match`), без застосунку: тест малює текст сам і дивиться,
/// що вона каже. Навіщо (BACKLOG «Тест великого шрифту залежить від годинника»): у рядку списку стан «Увімкнено
/// сьогодні о 14:14» має час — поточний, від годинника, — і цифри однакової ширини (`.monospacedDigit()`). Вузька
/// «1» стоїть у широкій комірці, тож проміжок між нею й сусідньою цифрою — майже пробіл. На знімку 2× (iPhone SE)
/// на бурштиновій картці він ≈ 12 px при порозі пробілу 10 px, а в слові, яке перевірка малює сама чорним на білому,
/// — на піксель-два вужчий. Тож на екрані «14:14» ділилося на шматки 6 · 28 · 12 pt, а в малюнку перевірки — на
/// 41 · 12, і `LargeTextWholeWordsUITests.testListRowsAreWholeWordsAtAccessibility1` падав на «iPhone SE narrow» лише
/// в деякі хвилини (16:11, 16:17, 16:21, 14:14). Годинник рядка стану iOS тут ні до чого: він вище за список і в
/// знімок не потрапляє; «час» — це час перемикання в стані рядка.
///
/// Вимоги: ціле слово — ціле, хоч би як його внутрішні проміжки поділили на шматки (час будь-якої хвилини доби й
/// будь-яке зміщення на частку пікселя); а порване слово, перенос з дефісом і трикрапку перевірка, як і раніше, ловить.
final class WholeWordsCheckTests: XCTestCase {
    /// Стан у рядку списку на accessibility1 — `.footnote.weight(.medium)` з цифрами однакової ширини.
    private let statusFont = LargestFont.font(.footnote, weight: .medium, category: .accessibilityMedium, monospacedDigits: true)
    /// Масштаб знімка (iPhone SE — 2, iPhone 17e — 3) і частка пункту, на яку зсувається початок рядка: слово падає
    /// на різні частки пікселя, як на екрані. На 2× проміжок «1» — сусідня цифра (≈ 12 px) лише на піксель-два ширший
    /// за поріг пробілу (10 px), тож зсувів там більше.
    private let canvases: [(scale: CGFloat, offset: CGFloat)] = [(2, 0), (2, 0.1), (2, 0.25), (2, 0.4), (3, 0), (3, 0.17)]
    /// Увімкнений рядок списку: стан — `Theme.onTone` з непрозорістю 0,8 на бурштиновій картці (255, 200, 61). На
    /// кольоровому тлі текстом вважаються лише серцевини букв (згладжені краї — не нейтральні), тож проміжки між
    /// буквами на знімку ширші, ніж у слові, яке перевірка малює чорним на білому.
    private let textColor = UIColor(red: 0x16 / 255, green: 0x18 / 255, blue: 0x1D / 255, alpha: 0.8)
    private let cardColor = UIColor(red: 1, green: 200 / 255, blue: 61 / 255, alpha: 1)

    /// «Увімкнено сьогодні о ГГ:ХХ» («об» об 11-й) одним рядком — цілими словами за будь-якого часу доби: усі години,
    /// хвилини з кроком 7 і ті, на яких тест падав, кожен час — з кількома зсувами на частку пікселя.
    @MainActor
    func testStatusWithAnyTimeIsWholeWords() throws {
        let minutes = Set(stride(from: 0, to: 24 * 60, by: 7)).union([16 * 60 + 11, 16 * 60 + 17, 16 * 60 + 21, 14 * 60 + 14])
        let em = statusFont.pointSize
        // Ширини слів — один раз на масштаб: «Увімкнено», «сьогодні», «о»/«об» однакові для всіх хвилин, а кожен час —
        // для всіх зсувів одного масштабу.
        var widths: [CGFloat: [String: WholeWords.ExpectedWord]] = [:]
        func expected(_ word: String, scale: CGFloat) throws -> WholeWords.ExpectedWord {
            if let cached = widths[scale]?[word] { return cached }
            let measured = try XCTUnwrap(WholeWords.expectedWords([WholeWords.Word(text: word, font: statusFont)], scale: scale).first,
                                         "Не вдалося намалювати «\(word)»")
            widths[scale, default: [:]][word] = measured
            return measured
        }
        var failures: [String] = []
        for minute in minutes.sorted() {
            let text = status(hour: minute / 60, minute: minute % 60)
            let words = LargestFont.words(in: text)
            for canvas in canvases {
                let bitmap = try XCTUnwrap(render([text], canvas: canvas), "Не вдалося намалювати «\(text)»")
                let result = WholeWords.match(bitmap, expected: try words.map { try expected($0, scale: canvas.scale) }, em: em)
                if !result.matched {
                    failures.append("«\(text)» (\(Int(canvas.scale))×, зсув \(canvas.offset) pt): \(result.details)")
                }
            }
        }
        XCTAssertTrue(failures.isEmpty,
                      "Ціле слово з часом визнано порваним у \(failures.count) випадках, наприклад: \(failures.prefix(3).joined(separator: " | "))")
    }

    /// Звичайний перенос між словами — цілими словами.
    @MainActor
    func testWrapBetweenWordsIsWholeWords() throws {
        let words = LargestFont.words(in: "Увімкнено сьогодні о 16:11").map { WholeWords.Word(text: $0, font: statusFont) }
        for canvas in canvases {
            let bitmap = try XCTUnwrap(render(["Увімкнено сьогодні", "о 16:11"], canvas: canvas))
            let result = WholeWords.match(bitmap, words: words)
            XCTAssertTrue(result.matched, "Перенос між словами (\(Int(canvas.scale))×, зсув \(canvas.offset) pt) визнано порваним словом: \(result.details)")
        }
    }

    /// Перенос з дефісом посеред слова («Уві-» / «мкнено») — не цілими словами.
    @MainActor
    func testHyphenatedWordIsCaught() throws {
        try expectCaught(["Уві-", "мкнено сьогодні о 16:11"], text: "Увімкнено сьогодні о 16:11", what: "Перенос з дефісом «Уві-/мкнено»")
    }

    /// Розрив посеред слова без дефіса («Увімк» / «нено») — не цілими словами.
    @MainActor
    func testWordBrokenWithoutHyphenIsCaught() throws {
        try expectCaught(["Увімк", "нено сьогодні о 16:11"], text: "Увімкнено сьогодні о 16:11", what: "Розрив «Увімк/нено»")
    }

    /// Розрив посеред часу («16:» / «11») — не цілими словами.
    @MainActor
    func testTimeBrokenAcrossLinesIsCaught() throws {
        try expectCaught(["Увімкнено сьогодні о 16:", "11"], text: "Увімкнено сьогодні о 16:11", what: "Розрив часу «16:/11»")
    }

    /// Трикрапка замість кінця тексту («… о 1…») — не цілими словами.
    @MainActor
    func testTruncationIsCaught() throws {
        try expectCaught(["Увімкнено сьогодні о 1…"], text: "Увімкнено сьогодні о 16:11", what: "Трикрапка «о 1…»")
    }

    /// Порване слово посеред рядка, коли видно лише частину тексту (знімок під час прокрутки): «сьо-» / «годні».
    @MainActor
    func testBrokenWordInVisiblePartIsCaught() throws {
        let words = LargestFont.words(in: "Увімкнено сьогодні о 16:11").map { WholeWords.Word(text: $0, font: statusFont) }
        for canvas in canvases {
            let bitmap = try XCTUnwrap(render(["Увімкнено сьо-", "годні о 16:11"], canvas: canvas))
            let result = WholeWords.match(bitmap, words: words, startsAtTop: false, endsAtBottom: false)
            XCTAssertFalse(result.matched, "Порване «сьо-/годні» у частині тексту (\(Int(canvas.scale))×, зсув \(canvas.offset) pt) не помічено: \(result.details)")
        }
    }

    // MARK: - «Додати нагадування» на великому шрифті

    /// «+ Додати нагадува-» / «ння» (так кнопка переносилася на «iPhone SE narrow» з accessibility XXXL, знахідка tester
    /// 2026-12-11) — не цілими словами за жодного кегля, як перевіряє `AddSwitchRemindersLargeTextUITests`.
    @MainActor
    func testAddReminderHyphenatedIsCaught() throws {
        for scale in [CGFloat(2), 3] {
            let bitmap = try XCTUnwrap(renderAddReminder(["+ Додати нагадува-", "ння"], scale: scale))
            let result = addReminderMatch(bitmap)
            XCTAssertFalse(result.matched, "«нагадува-/ння» (\(Int(scale))×) не помічено: \(result.details)")
        }
    }

    /// «+ Додати» / «нагадування» — цілими словами (плюс на початку пропускається): перевірка не хибить на цілих словах.
    @MainActor
    func testAddReminderWrappedBetweenWordsIsWholeWords() throws {
        for scale in [CGFloat(2), 3] {
            let bitmap = try XCTUnwrap(renderAddReminder(["+ Додати", "нагадування"], scale: scale))
            let result = addReminderMatch(bitmap)
            XCTAssertTrue(result.matched, "«+ Додати / нагадування» (\(Int(scale))×) визнано порваним: \(result.details)")
        }
    }

    // MARK: - Допоміжне

    /// Стан рядка, як його пише застосунок (`SwitchFormatting.status` і `SwitchFormatting.time`): «Увімкнено сьогодні
    /// о 09:05», перед 11-ю годиною — «об».
    private func status(hour: Int, minute: Int) -> String {
        let preposition = hour == 11 ? "об" : "о"
        return "Увімкнено сьогодні \(preposition) \(String(format: "%02d:%02d", hour, minute))"
    }

    /// Перевірка кнопки «Додати нагадування» з `AddSwitchRemindersLargeTextUITests`: `.body.weight(.medium)` якогось
    /// кегля від accessibility XXXL до large, з одним шматком-плюсом на початку.
    private func addReminderMatch(_ bitmap: ScreenshotBitmap) -> (matched: Bool, details: String) {
        let largest = LargestFont.font(.body, weight: .medium).pointSize
        let regular = LargestFont.font(.body, weight: .medium, category: .large).pointSize
        return WholeWords.matchAtSomeSize(bitmap, text: "Додати нагадування", sizes: Array(stride(from: largest, through: regular, by: -0.5)),
                                          weight: .medium, ignoringLeadingPieces: 1)
    }

    /// Рядки `lines` шрифтом `.body.weight(.medium)` на accessibility XXXL кольором `Theme.ink` на білому (кнопка на
    /// картці `Theme.surface` у світлій темі), у масштабі `scale`.
    private func renderAddReminder(_ lines: [String], scale: CGFloat) -> ScreenshotBitmap? {
        render(lines, font: LargestFont.font(.body, weight: .medium),
               textColor: UIColor(red: 0x16 / 255, green: 0x18 / 255, blue: 0x1D / 255, alpha: 1), background: .white,
               canvas: (scale, 0))
    }

    @MainActor
    private func expectCaught(_ lines: [String], text: String, what: String,
                              file: StaticString = #filePath, line: UInt = #line) throws {
        let words = LargestFont.words(in: text).map { WholeWords.Word(text: $0, font: statusFont) }
        for canvas in canvases {
            let bitmap = try XCTUnwrap(render(lines, canvas: canvas), file: file, line: line)
            let result = WholeWords.match(bitmap, words: words)
            XCTAssertFalse(result.matched, "\(what) (\(Int(canvas.scale))×, зсув \(canvas.offset) pt) не помічено: \(result.details)",
                           file: file, line: line)
        }
    }

    /// Малює рядки `lines` шрифтом стану кольором `textColor` на `cardColor` (як стан в увімкненому рядку списку), кожен
    /// з початку `canvas.offset` (pt), з полями, у масштабі `canvas.scale`.
    private func render(_ lines: [String], canvas: (scale: CGFloat, offset: CGFloat)) -> ScreenshotBitmap? {
        render(lines, font: statusFont, textColor: textColor, background: cardColor, canvas: canvas)
    }

    /// Малює рядки `lines` шрифтом `font` кольором `textColor` на `background`, кожен з початку `canvas.offset` (pt), з
    /// полями, у масштабі `canvas.scale`.
    private func render(_ lines: [String], font: UIFont, textColor: UIColor, background: UIColor,
                        canvas: (scale: CGFloat, offset: CGFloat)) -> ScreenshotBitmap? {
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: textColor]
        let strings = lines.map { NSAttributedString(string: $0, attributes: attributes) }
        let padding: CGFloat = 8
        let lineHeight = ceil(font.lineHeight)
        let width = ceil(strings.map { $0.size().width }.max() ?? 0) + 2 * padding + 1
        let height = lineHeight * CGFloat(lines.count) + 2 * padding
        let format = UIGraphicsImageRendererFormat()
        format.scale = canvas.scale
        format.opaque = true
        format.preferredRange = .standard
        let image = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            background.setFill()
            context.fill(CGRect(origin: .zero, size: context.format.bounds.size))
            for (index, string) in strings.enumerated() {
                string.draw(at: CGPoint(x: padding + canvas.offset, y: padding + CGFloat(index) * lineHeight))
            }
        }
        guard let cgImage = image.cgImage else { return nil }
        return ScreenshotBitmap(cgImage, scale: canvas.scale)
    }
}
