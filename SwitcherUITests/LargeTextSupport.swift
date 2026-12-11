import UIKit
import XCTest

/// Найбільший розмір шрифту (accessibility XXXL): системний аргумент UIKit, діє лише на процес застосунку.
let largestFontLaunchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
/// Найменший із розмірів доступності (accessibility M, у SwiftUI — `accessibility1`).
let accessibility1LaunchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityM"]

/// Шрифти застосунку, як їх рахує сам тест (процес тестів теж на iOS, у тому ж симуляторі, з тими самими
/// системними шрифтами). Розмір береться для стилю тексту на заданому розмірі (за замовчуванням — найбільшому,
/// `accessibilityExtraExtraExtraLarge`) незалежно від налаштування самого симулятора.
///
/// XCUITest віддає повну мітку навіть обрізаного трикрапкою тексту, тож обрізання й розрив слова видно лише
/// з розмірів: напис, у якому ціле слово не вміщається по ширині, або нижчий, ніж потрібно тексту, переносячи
/// лише між словами, — обрізаний чи порваний.
enum LargestFont {
    /// Шрифт стилю `style` (як `Font.<style>` у SwiftUI) з накресленням `weight` на розмірі `category`;
    /// `monospacedDigits` — як `.monospacedDigit()`.
    static func font(_ style: UIFont.TextStyle, weight: UIFont.Weight,
                     category: UIContentSizeCategory = .accessibilityExtraExtraExtraLarge,
                     monospacedDigits: Bool = false) -> UIFont {
        let traits = UITraitCollection(preferredContentSizeCategory: category)
        let size = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits).pointSize
        return monospacedDigits
            ? UIFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
            : UIFont.systemFont(ofSize: size, weight: weight)
    }

    /// `.largeTitle.bold()` на розмірі `category` — заголовок головного екрана «Перемикачі».
    static func largeTitleBold(_ category: UIContentSizeCategory) -> UIFont {
        font(.largeTitle, weight: .bold, category: category)
    }

    /// `.title2.bold()` — «Поки що жодного перемикача».
    static var title2Bold: UIFont { font(.title2, weight: .bold) }
    /// `.subheadline` — опис під ним.
    static var subheadline: UIFont { font(.subheadline, weight: .regular) }
    /// `.headline` — текст кнопки «Додати перемикач» (напівжирний, розміру `body`).
    static var headline: UIFont { font(.headline, weight: .semibold) }
    /// `.body.weight(.medium)` — «Увімкнено» / «Вимкнено» в рядку історії.
    static var bodyMedium: UIFont { font(.body, weight: .medium) }
    /// `capsStyle()` — дата над заголовком: `.footnote.weight(.semibold)`, великими літерами, `tracking(0.5)`.
    static func caps(_ category: UIContentSizeCategory = .accessibilityExtraExtraExtraLarge) -> UIFont {
        font(.footnote, weight: .semibold, category: category)
    }
    static let capsTracking: CGFloat = 0.5

    /// Розміри шрифту від звичайного до найбільшого, по зростанню, з назвами `DynamicTypeSize` у SwiftUI.
    static let sizeCategories: [(category: UIContentSizeCategory, name: String)] = [
        (.large, "large"), (.extraLarge, "xLarge"), (.extraExtraLarge, "xxLarge"), (.extraExtraExtraLarge, "xxxLarge"),
        (.accessibilityMedium, "accessibility1"), (.accessibilityLarge, "accessibility2"),
        (.accessibilityExtraLarge, "accessibility3"), (.accessibilityExtraExtraLarge, "accessibility4"),
        (.accessibilityExtraExtraExtraLarge, "accessibility5")
    ]

    /// Межа розміру заголовка «Перемикачі» (рішення 2026-12-09): у застосунку —
    /// `.dynamicTypeSize(...DynamicTypeSize.accessibility2)` (`.largeTitle.bold()` 48 pt). Це найбільший розмір, при
    /// якому слово (278,1 pt) + проміжок 8 pt + кружечок «+» 44 pt уміщаються в один рядок на найвужчому iPhone
    /// з iOS 18 (375 pt, iPhone SE 3) з полями по 20 pt: 330,1 ≤ 335. На `accessibility3` — 352,8, уже ні.
    static let titleLimit = UIContentSizeCategory.accessibilityLarge
    static let titleLimitName = "accessibility2"
    /// Ширина найвужчого iPhone з iOS 18, поля головного екрана, кружечок «+» і проміжок між ним і заголовком.
    static let narrowestScreenWidth: CGFloat = 375
    static let headerSideInset: CGFloat = 20
    static let plusCircleSize: CGFloat = 44
    static let titlePlusSpacing: CGFloat = 8

    /// Ширина слова (типографська, з кернінгом `kern`, якщо є).
    static func width(of word: String, font: UIFont, kern: CGFloat? = nil) -> CGFloat {
        var attributes: [NSAttributedString.Key: Any] = [.font: font]
        if let kern { attributes[.kern] = kern }
        return ceil(NSAttributedString(string: word, attributes: attributes).size().width)
    }

    /// Ширина найширшого слова тексту (слова — між звичайними пробілами й переносами рядка; нерозривний
    /// пробіл слова не розділяє).
    static func widestWord(in text: String, font: UIFont, kern: CGFloat? = nil) -> (word: String, width: CGFloat) {
        words(in: text)
            .map { ($0, width(of: $0, font: font, kern: kern)) }
            .max { $0.1 < $1.1 } ?? ("", 0)
    }

    static func words(in text: String) -> [String] {
        text.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)
    }

    /// Висота тексту, перенесеного між словами по ширині `width` (без переносів зі знаком «-»).
    static func wrappedHeight(of text: String, font: UIFont, width: CGFloat) -> CGFloat {
        let string = NSAttributedString(string: text, attributes: [.font: font])
        let rect = string.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                       options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        return ceil(rect.height)
    }
}

// MARK: - Цілі слова на знімку

/// Перевірка «цілими словами» пікселями знімка. Текст на знімку ділиться на рядки (смуги по висоті), а рядки — на
/// «слова» (групи букв, між якими проміжок не менший за `wordGap`). Кожне слово тексту тест малює сам тим самим
/// шрифтом і ділить так само. Якщо всі слова цілі, послідовність ширин на знімку (рядок за рядком, зліва направо)
/// збігається з послідовністю ширин слів. Перенос з дефісом («Уві-/мкнено»), розрив без дефіса («Увімк/нено»)
/// і трикрапка («СЕРЕДА, 9…») дають шматки, яких серед слів немає, — і послідовність не збігається.
///
/// Текстом вважаються нейтральні (сірі чи чорні) пікселі, темніші за світле тло: так кольорові емодзі, тло
/// картки кольору перемикача й світлий кружечок під значком не плутаються з текстом. Тому — лише світла тема.
enum WholeWords {
    /// Слово тексту з його шрифтом.
    struct Word {
        let text: String
        let font: UIFont
        var kern: CGFloat? = nil
    }

    /// Нейтральний і достатньо темний піксель — серцевина букви (ink, muted, onTone на картці).
    static func isTextPixel(_ color: ScreenshotBitmap.RGB) -> Bool {
        let high = max(color.r, color.g, color.b)
        let low = min(color.r, color.g, color.b)
        let luminance = (299 * color.r + 587 * color.g + 114 * color.b) / 1000
        return high - low <= 40 && luminance <= 125
    }

    /// Світлий нейтральний піксель — серцевина букви світлого тексту на темному тлі (текст пігулки «Додати перемикач»).
    static func isLightTextPixel(_ color: ScreenshotBitmap.RGB) -> Bool {
        let high = max(color.r, color.g, color.b)
        let low = min(color.r, color.g, color.b)
        let luminance = (299 * color.r + 587 * color.g + 114 * color.b) / 1000
        return high - low <= 40 && luminance >= 130
    }

    /// Найменший кегль серед слів: від нього рахуються проміжки між словами й рядками.
    static func em(of words: [Word]) -> CGFloat {
        words.map(\.font.pointSize).min() ?? 17
    }

    /// Ширини «слів» одного слова тексту, намальованого тестом чорним на білому в масштабі `scale`.
    static func expectedPieces(of word: Word, em: CGFloat, scale: CGFloat) -> [CGFloat] {
        var attributes: [NSAttributedString.Key: Any] = [.font: word.font, .foregroundColor: UIColor.black]
        if let kern = word.kern { attributes[.kern] = kern }
        let string = NSAttributedString(string: word.text, attributes: attributes)
        let padding: CGFloat = 8
        let size = string.size()
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        format.preferredRange = .standard
        let image = UIGraphicsImageRenderer(size: CGSize(width: ceil(size.width) + 2 * padding,
                                                         height: ceil(size.height) + 2 * padding), format: format)
            .image { context in
                UIColor.white.setFill()
                context.fill(CGRect(origin: .zero, size: context.format.bounds.size))
                string.draw(at: CGPoint(x: padding, y: padding))
            }
        guard let cgImage = image.cgImage, let bitmap = ScreenshotBitmap(cgImage, scale: scale) else { return [] }
        // Слово намальоване саме, без сусідів і шуму: тонке «—» теж рахується, хоча нижче за поріг рядка.
        return bitmap.wordPieces(em: em, dropEdgeLines: false, minLineHeight: 0.04).flatMap { $0 }
    }

    /// Очікувані ширини (з допуском кожна) для слів `words` по порядку.
    static func expected(_ words: [Word], scale: CGFloat) -> [(width: CGFloat, tolerance: CGFloat, word: String)] {
        let em = em(of: words)
        return words.flatMap { word in
            expectedPieces(of: word, em: em, scale: scale)
                .map { ($0, max(2, word.font.pointSize * 0.06), word.text) }
        }
    }

    /// Чи збігаються знайдені ширини `found` з відрізком очікуваних `expected`, що починається з `offset`.
    static func matches(_ found: [CGFloat], _ expected: [(width: CGFloat, tolerance: CGFloat, word: String)], at offset: Int) -> Bool {
        guard offset >= 0, offset + found.count <= expected.count else { return false }
        return found.indices.allSatisfy { abs(found[$0] - expected[offset + $0].width) <= expected[offset + $0].tolerance }
    }

    static func describe(_ lines: [[CGFloat]]) -> String {
        lines.map { "[" + $0.map { String(format: "%.0f", $0) }.joined(separator: " ") + "]" }.joined(separator: " ")
    }

    static func describe(_ expected: [(width: CGFloat, tolerance: CGFloat, word: String)]) -> String {
        expected.map { String(format: "%@ %.0f", $0.word, $0.width) }.joined(separator: " · ")
    }
}

/// Пікселі знімка в sRGB (рядок 0 — верх знімка).
struct ScreenshotBitmap {
    let width: Int
    let height: Int
    /// Пікселів на пункт.
    let scale: CGFloat
    private let bytes: [UInt8]

    init?(_ screenshot: XCUIScreenshot, pointWidth: CGFloat) {
        guard let image = screenshot.image.cgImage, pointWidth > 0 else { return nil }
        self.init(image, scale: CGFloat(image.width) / pointWidth)
    }

    init?(_ image: CGImage, scale: CGFloat) {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let width = image.width
        let height = image.height
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.width = width
        self.height = height
        self.scale = scale
        self.bytes = buffer
    }

    /// Частина знімка: прямокутник `rect` у пунктах (відносно лівого верхнього кута знімка).
    func cropped(to rect: CGRect) -> ScreenshotBitmap? {
        let pixels = CGRect(x: rect.minX * scale, y: rect.minY * scale, width: rect.width * scale, height: rect.height * scale)
            .integral.intersection(CGRect(x: 0, y: 0, width: width, height: height))
        guard !pixels.isEmpty else { return nil }
        var buffer = [UInt8]()
        buffer.reserveCapacity(Int(pixels.width) * Int(pixels.height) * 4)
        for y in Int(pixels.minY)..<Int(pixels.maxY) {
            let start = (y * width + Int(pixels.minX)) * 4
            buffer.append(contentsOf: bytes[start..<(start + Int(pixels.width) * 4)])
        }
        return ScreenshotBitmap(width: Int(pixels.width), height: Int(pixels.height), scale: scale, bytes: buffer)
    }

    private init(width: Int, height: Int, scale: CGFloat, bytes: [UInt8]) {
        self.width = width
        self.height = height
        self.scale = scale
        self.bytes = bytes
    }

    /// Той самий знімок, де все поза капсулою, вписаною в його межі (заокруглення — половина висоти), і ще
    /// `inset` пунктів усередину від її краю замінено кольором `fill`: тло екрана довкола пігулки й згладжений край
    /// капсули (суміш її кольору з тлом) не плутаються з текстом.
    func maskedOutsideCapsule(fill: RGB, inset: CGFloat = 2) -> ScreenshotBitmap {
        var buffer = bytes
        let margin = Double(inset * scale)
        let center = Double(height) / 2
        let radius = center - margin
        for y in 0..<height {
            let dy = Double(y) + 0.5 - center
            // Рядки в межах `inset` від верху й низу — увесь рядок поза капсулою.
            let half = abs(dy) < radius ? (radius * radius - dy * dy).squareRoot() : -Double(width)
            let left = center - half
            let right = Double(width) - center + half
            for x in 0..<width where Double(x) + 0.5 < left || Double(x) + 0.5 > right {
                let index = (y * width + x) * 4
                buffer[index] = UInt8(fill.r)
                buffer[index + 1] = UInt8(fill.g)
                buffer[index + 2] = UInt8(fill.b)
            }
        }
        return ScreenshotBitmap(width: width, height: height, scale: scale, bytes: buffer)
    }

    struct RGB: CustomStringConvertible {
        let r: Int, g: Int, b: Int
        func distance(to other: RGB) -> Int { max(abs(r - other.r), abs(g - other.g), abs(b - other.b)) }
        var description: String { "(\(r), \(g), \(b))" }
    }

    func color(x: Int, y: Int) -> RGB {
        let x = min(max(x, 0), width - 1)
        let y = min(max(y, 0), height - 1)
        let index = (y * width + x) * 4
        return RGB(r: Int(bytes[index]), g: Int(bytes[index + 1]), b: Int(bytes[index + 2]))
    }

    /// Кількість рядків тексту (смуг по висоті) з пікселями, для яких `matches` істинне. Рядок пікселів
    /// зараховується, якщо таких пікселів у ньому принаймні два і вони розкинулися по ширині не менше ніж
    /// на `minExtent` пунктів (так кружечок-позначка в рядку історії не вважається текстом). Смуги, між якими
    /// менше 2 pt, зливаються; смуги нижчі за 3 pt (шум згладжування) не рахуються.
    func textLineCount(minExtent: CGFloat, where matches: (RGB) -> Bool) -> Int {
        var qualifying = [Bool](repeating: false, count: height)
        for y in 0..<height {
            var minX = Int.max, maxX = Int.min, count = 0
            for x in 0..<width where matches(color(x: x, y: y)) {
                minX = min(minX, x)
                maxX = max(maxX, x)
                count += 1
            }
            qualifying[y] = count >= 2 && CGFloat(maxX - minX) >= minExtent * scale
        }
        return bands(of: qualifying, mergeGap: Int(2 * scale), minHeight: Int(3 * scale)).count
    }

    /// Рядки тексту (`WholeWords.isTextPixel`) зверху вниз, у кожному — ширини «слів» (пункти) зліва направо.
    /// Між рядками проміжок більший за 0,15 em (крапка над «і» лишається зі своїм рядком), між словами — не менший
    /// за 0,22 em (пробіл), а букви в слові ближчі. Смуги нижчі за 0,2 em (окремі крапки, шум) не рахуються;
    /// `dropEdgeLines` — відкинути рядки, що торкаються верху чи низу знімка (обрізані краєм екрана);
    /// `minLineHeight` — найменша висота рядка в em.
    /// `isText` — який піксель вважати текстом (за замовчуванням темний текст на світлому тлі).
    func wordPieces(em: CGFloat, dropEdgeLines: Bool, minLineHeight: CGFloat = 0.2,
                    isText isTextPixel: (RGB) -> Bool = WholeWords.isTextPixel) -> [[CGFloat]] {
        var text = [Bool](repeating: false, count: width * height)
        var rows = [Bool](repeating: false, count: height)
        for y in 0..<height {
            var count = 0
            for x in 0..<width where isTextPixel(color(x: x, y: y)) {
                text[y * width + x] = true
                count += 1
            }
            rows[y] = count >= 2
        }
        let lines = bands(of: rows, mergeGap: Int(0.15 * em * scale), minHeight: max(1, Int(minLineHeight * em * scale)))
            .filter { !dropEdgeLines || ($0.start > 0 && $0.end < height - 1) }
        return lines.map { line in
            var columns = [Bool](repeating: false, count: width)
            for x in 0..<width {
                columns[x] = (line.start...line.end).contains { text[$0 * width + x] }
            }
            // Шматки вужчі за 0,04 em — шум згладжування, а не букви.
            return bands(of: columns, mergeGap: Int(0.22 * em * scale), minHeight: max(1, Int(0.04 * em * scale)))
                .map { CGFloat($0.end - $0.start + 1) / scale }
        }
    }

    /// Відрізки, де `flags` істинне; відрізки з проміжком не більше `mergeGap` зливаються, коротші за `minHeight` відкидаються.
    private func bands(of flags: [Bool], mergeGap: Int, minHeight: Int) -> [(start: Int, end: Int)] {
        var result: [(start: Int, end: Int)] = []
        for index in flags.indices where flags[index] {
            if let last = result.last, index - last.end <= mergeGap + 1 {
                result[result.count - 1].end = index
            } else {
                result.append((index, index))
            }
        }
        return result.filter { $0.end - $0.start + 1 >= minHeight }
    }
}

extension XCTestCase {
    /// Текст `words` на знімку `bitmap` — цілими словами (див. `WholeWords`). `bitmap` — увесь елемент
    /// (`partial == false`) чи його видима частина: тоді рядки, обрізані краєм, відкидаються, а решта має бути
    /// суцільним відрізком слів — від початку, якщо видно верх елемента (`startsAtTop`), до кінця, якщо видно низ
    /// (`endsAtBottom`). `isText` — який піксель знімка вважати текстом (для світлого тексту на темному тлі —
    /// `WholeWords.isLightTextPixel`); очікувані слова тест завжди малює чорним на білому.
    @MainActor
    func expectWholeWordsOnScreenshot(_ bitmap: ScreenshotBitmap, words: [WholeWords.Word], what: String,
                                      startsAtTop: Bool = true, endsAtBottom: Bool = true,
                                      isText: (ScreenshotBitmap.RGB) -> Bool = WholeWords.isTextPixel,
                                      file: StaticString = #filePath, line: UInt = #line) {
        let result = WholeWords.match(bitmap, words: words, startsAtTop: startsAtTop, endsAtBottom: endsAtBottom, isText: isText)
        XCTAssertTrue(result.matched,
                      "\(what): текст не цілими словами — порване слово, перенос з дефісом чи трикрапка. \(result.details)",
                      file: file, line: line)
    }
}

extension WholeWords {
    /// Перевірка `expectWholeWordsOnScreenshot` без твердження: чи текст `words` на знімку `bitmap` цілими словами,
    /// і що саме знайдено (для повідомлення про помилку).
    static func match(_ bitmap: ScreenshotBitmap, words: [Word], startsAtTop: Bool = true, endsAtBottom: Bool = true,
                      isText: (ScreenshotBitmap.RGB) -> Bool = isTextPixel) -> (matched: Bool, details: String) {
        let em = Self.em(of: words)
        let lines = bitmap.wordPieces(em: em, dropEdgeLines: !(startsAtTop && endsAtBottom), isText: isText)
        let found = lines.flatMap { $0 }
        let expected = Self.expected(words, scale: bitmap.scale)
        let offsets: [Int]
        switch (startsAtTop, endsAtBottom) {
        case (true, _): offsets = [0]
        case (false, true): offsets = [expected.count - found.count]
        case (false, false): offsets = Array(0...max(0, expected.count - found.count))
        }
        let fullCount = !(startsAtTop && endsAtBottom) || found.count == expected.count
        let matched = fullCount && !found.isEmpty && offsets.contains { Self.matches(found, expected, at: $0) }
        return (matched, "На екрані (ширини шматків по рядках, pt): \(Self.describe(lines)); очікувані слова: \(Self.describe(expected))")
    }
}

// MARK: - Кроки тестів великого шрифту

extension XCTestCase {
    /// Запускає застосунок у тестовому режимі зі світлою темою (кольори для аналізу пікселів; після тесту
    /// повертається тема, що була), скинутим станом картинки-перемикача й додатковими аргументами `arguments`
    /// (наприклад, `largestFontLaunchArguments`).
    @MainActor
    func launchInLightTheme(arguments: [String]) -> XCUIApplication {
        let original = XCUIDevice.shared.appearance
        addTeardownBlock { @MainActor in
            XCUIDevice.shared.appearance = original
        }
        XCUIDevice.shared.appearance = .light
        return XCUIApplication.launchedForTesting(arguments: arguments + [LaunchArgument.resetEmptyStateToggle])
    }

    /// Прикладає знімок до результатів тесту (лишається й після успіху).
    @MainActor
    func attach(_ screenshot: XCUIScreenshot, named name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Верх видимої частини екрана перемикача — низ панелі навігації.
    @MainActor
    func switchScreenTop(in app: XCUIApplication) -> CGFloat {
        let bar = app.navigationBars.firstMatch
        return bar.exists ? bar.frame.maxY : app.windows.element(boundBy: 0).frame.minY
    }

    /// На відкритому екрані перемикача вибирає колір `tone` (`SwitchTone.rawValue`).
    @MainActor
    func selectTone(_ tone: String, onSwitchScreenOf app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let option = app.buttons[AccessibilityID.toneOption(tone)]
        XCTAssertTrue(option.waitForExistence(timeout: uiTimeout), "Немає кольору \(tone) на екрані перемикача", file: file, line: line)
        reveal(option, below: switchScreenTop(in: app), in: app, file: file, line: line)
        option.tap()
        XCTAssertTrue(waitForSelected(option), "Натискання не обрало колір \(tone)", file: file, line: line)
    }

    /// На відкритому екрані перемикача вибирає значок `symbol` (назва символу) з основних (комірка сітки `iconOption`).
    @MainActor
    func selectIcon(_ symbol: String, onSwitchScreenOf app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let option = app.buttons[AccessibilityID.iconOption(symbol)]
        // Сітка значків з'являється в дереві доступності, лише коли її видно: на великому шрифті — після прокрутки.
        let window = app.windows.element(boundBy: 0)
        let edge = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: window.frame.maxX - 8, dy: window.frame.height * 0.7))
        for _ in 0..<8 where !option.waitForExistence(timeout: 2) {
            edge.press(forDuration: 0.05, thenDragTo: edge.withOffset(CGVector(dx: 0, dy: -window.frame.height * 0.25)),
                       withVelocity: .default, thenHoldForDuration: 0.05)
        }
        XCTAssertTrue(option.waitForExistence(timeout: uiTimeout), "Немає значка \(symbol) на екрані перемикача", file: file, line: line)
        reveal(option, below: switchScreenTop(in: app), in: app, file: file, line: line)
        option.tap()
        XCTAssertTrue(waitForSelected(option), "Натискання не обрало значок \(symbol)", file: file, line: line)
    }

    /// Як спільна `reveal`, але без інерції: на iPhone SE з найбільшим шрифтом видима частина списку під нерухомою
    /// шапкою — лише ~290 pt, і звичайний жест після відпускання докручує список ще на 270–380 pt, перескакуючи
    /// смугу, де кнопку видно повністю. Тут кожен жест тягне рівно на відстань від середини кнопки до середини
    /// видимої частини, повільно й з утриманням пальця в кінці (список зупиняється разом з пальцем), і після
    /// кожного жесту знову перевіряє, де кнопка. Межі видимості ті самі, що в `reveal`: від `top` до низу вікна без
    /// 40 pt смужки «додому»; жест — по правому полю екрана (8 pt від краю), поза картками й кнопками.
    @MainActor
    func revealWithoutMomentum(_ element: XCUIElement, below top: CGFloat, in app: XCUIApplication,
                               file: StaticString = #filePath, line: UInt = #line) {
        let window = app.windows.element(boundBy: 0)
        let screen = window.frame
        let origin = window.coordinate(withNormalizedOffset: .zero)
        let x = screen.maxX - 8
        let bottom = screen.maxY - 40
        let edgeInset: CGFloat = 12
        let maxStep = max(bottom - top - 2 * edgeInset, 20)
        settle(element, file: file, line: line)
        for _ in 0..<16 {
            let frame = element.frame
            if frame.minY >= top, frame.maxY <= bottom { break }
            // > 0 — вміст треба підняти (палець веде вгору), < 0 — опустити.
            let delta = frame.midY - (top + bottom) / 2
            let step = min(abs(delta), maxStep)
            let startY = delta > 0 ? bottom - edgeInset : top + edgeInset
            let endY = delta > 0 ? startY - step : startY + step
            let start = origin.withOffset(CGVector(dx: x, dy: startY))
            let end = origin.withOffset(CGVector(dx: x, dy: endY))
            start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.5)
            settle(element, file: file, line: line)
        }
        XCTAssertTrue(element.frame.minY >= top && element.frame.maxY <= bottom,
                      "Не вдалося показати повністю «\(element.label)»: \(element.frame), видно від \(top) до \(bottom)",
                      file: file, line: line)
    }
}

extension XCTestCase {
    /// Текст `words` в елементі — цілими словами (див. `WholeWords`), навіть коли елемент вищий за видиму частину
    /// екрана: спершу показується верх елемента, далі екран гортається невеликими кроками (третина видимої висоти,
    /// по правому полю), і кожна видима частина — знімок екрана, обрізаний до неї, — має бути суцільним відрізком
    /// слів: перша — від початку тексту, остання — до кінця. Видима частина — `visibleArea()` без нижніх 40 pt
    /// (там смужка «додому», що лягає на текст).
    @MainActor
    func expectWholeWordsWhileScrolling(_ element: XCUIElement, words: [WholeWords.Word], what: String,
                                        visibleArea: () -> CGRect, in app: XCUIApplication,
                                        file: StaticString = #filePath, line: UInt = #line) throws {
        let window = app.windows.element(boundBy: 0)
        let x = window.frame.maxX - 8
        let origin = window.coordinate(withNormalizedOffset: .zero)
        let lineHeight = words.map(\.font.lineHeight).min() ?? 20
        func area() -> CGRect {
            var rect = visibleArea()
            rect.size.height -= 40
            return rect
        }
        func drag(_ distance: CGFloat) {
            let rect = area()
            let start = origin.withOffset(CGVector(dx: x, dy: distance < 0 ? rect.minY + rect.height * 0.8 : rect.minY + rect.height * 0.2))
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance)),
                        withVelocity: .slow, thenHoldForDuration: 0.3)
            settle(element, file: file, line: line)
        }
        settle(element, file: file, line: line)
        for _ in 0..<10 where element.frame.minY < area().minY - 0.5 {
            drag(area().height / 3)
        }
        var sawTop = false
        var sawBottom = false
        for step in 0..<24 {
            let frame = element.frame
            let rect = area()
            let visible = frame.intersection(rect)
            let startsAtTop = frame.minY >= rect.minY - 0.5
            let endsAtBottom = frame.maxY <= rect.maxY + 0.5
            if visible.height >= 2 * lineHeight || (startsAtTop && endsAtBottom) {
                let screenshot = app.screenshot()
                attach(screenshot, named: "\(what) — частина \(step + 1)")
                let bitmap = try XCTUnwrap(ScreenshotBitmap(screenshot, pointWidth: window.frame.width)?.cropped(to: visible),
                                           "Не вдалося прочитати знімок екрана", file: file, line: line)
                expectWholeWordsOnScreenshot(bitmap, words: words, what: "\(what) (частина \(step + 1))",
                                             startsAtTop: startsAtTop, endsAtBottom: endsAtBottom, file: file, line: line)
                sawTop = sawTop || startsAtTop
                sawBottom = sawBottom || endsAtBottom
            }
            if endsAtBottom { break }
            drag(-rect.height / 3)
        }
        XCTAssertTrue(sawTop, "\(what): не видно початку тексту", file: file, line: line)
        XCTAssertTrue(sawBottom, "\(what): не вдалося докрутити до кінця тексту", file: file, line: line)
    }
}
