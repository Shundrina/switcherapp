import UIKit
import XCTest

/// Панель «Скасувати» у вікні «Новий перемикач» на найвужчому iPhone з великим шрифтом (рішення 2026-12-11: своя
/// панель замість системного меню). Знахідка tester 2026-12-11: на iOS 26 системне меню — спливне вікно посеред
/// екрана, і в ньому рвуться слова навіть на звичайному шрифті («нага-/дування не збережу-/ться»), а на «iPhone SE
/// narrow» з accessibility XXXL кнопку «Продовжити редагування» обрізано — натиснути її не можна.
///
/// Вимоги: текст панелі й обох кнопок — цілими словами (шрифт обмежено, як у карток, `accessibility4`); обидві кнопки
/// повністю на екрані й доступні для натискання на будь-якому розмірі; «Продовжити редагування» справді натискається;
/// коли кнопки стоять одна під одною, першою (вище) йде «Продовжити редагування» (рішення користувачки 2026-12-12:
/// «Продовжити редагування» — головна, пігулка з заливкою `ink`, як «Додати» й «Відкрити Параметри»; «Не зберігати» —
/// червоний текст без заливки, як «Видалити перемикач»). Колір кнопок тест не перевіряє — це робить tester.
///
/// Цілі слова — пікселями (`WholeWords`, як у `NotificationCardsWholeWordsUITests`). Шрифти панелі тест не фіксує:
/// шукає серед кеглів від найбільшого (`.title3` на accessibility XXXL) до `.subheadline` звичайного розміру з кроком
/// 0,5 pt і накреслень regular / medium / semibold той, з яким ширини «слів» на знімку збігаються зі словами тексту.
/// Колір тексту теж не фіксує: темний текст на світлому тлі, червоний текст на світлому тлі («Не зберігати») чи
/// світлий текст на темній чи кольоровій пігулці («Продовжити редагування» на `ink`). Порване слово дає зайвий
/// шматок, і кількість шматків не збігається за жодного шрифту.
///
/// Тести — у світлій темі. Проганяти на «iPhone SE narrow» (375 pt); на ширших екранах вони теж мають проходити.
final class AddSwitchDiscardPanelLargeTextUITests: XCTestCase {
    /// accessibility XL (у SwiftUI — `accessibility3`).
    private let accessibility3LaunchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Найбільший шрифт (accessibility XXXL — більший за межу панелі): цілі слова, обидві кнопки на екрані й
    /// натискаються.
    @MainActor
    func testDiscardPanelIsWholeWordsAtLargestFont() throws {
        try expectPanelWholeWordsAndTappable(arguments: largestFontLaunchArguments, size: "accessibility XXXL")
    }

    /// accessibility XL — посередині розмірів доступності.
    @MainActor
    func testDiscardPanelIsWholeWordsAtAccessibility3() throws {
        try expectPanelWholeWordsAndTappable(arguments: accessibility3LaunchArguments, size: "accessibility XL")
    }

    /// Найменший із розмірів доступності (accessibility M).
    @MainActor
    func testDiscardPanelIsWholeWordsAtSmallestAccessibilityFont() throws {
        try expectPanelWholeWordsAndTappable(arguments: accessibility1LaunchArguments, size: "accessibility M")
    }

    /// Звичайний шрифт: системне меню рвало слова й тут.
    @MainActor
    func testDiscardPanelIsWholeWordsAtRegularFont() throws {
        try expectPanelWholeWordsAndTappable(arguments: [], size: "звичайний")
    }

    /// Найбільший шрифт на найвужчому iPhone: обидві кнопки разом у рядок не вміщаються, тож стоять одна під одною —
    /// і першою (вище) йде головна «Продовжити редагування», під нею «Не зберігати».
    @MainActor
    func testKeepEditingIsFirstWhenButtonsStackAtLargestFont() throws {
        let app = launchInLightTheme(arguments: largestFontLaunchArguments)
        app.openAddSwitchScreen()
        app.addDraftReminderOnAddSwitchScreen()
        app.tapAddSwitchCancel()
        expectDiscardPanel(reminderWord: "1 нагадування", in: app)
        attach(app.screenshot(), named: "Панель «Скасувати», кнопки стовпцем")

        let keep = app.addSwitchKeepEditingButton.frame
        let discard = app.addSwitchDiscardButton.frame
        XCTAssertTrue(Self.areStacked(keep, discard),
                      "На найбільшому шрифті кнопки не стоять одна під одною: «Продовжити редагування» \(keep), «Не зберігати» \(discard)")
        XCTAssertLessThanOrEqual(keep.maxY, discard.minY + layoutTolerance,
                                 "Кнопки стовпцем: першою має йти «Продовжити редагування» (\(keep)), а не «Не зберігати» (\(discard))")
    }

    // MARK: - Перевірки

    /// Чернетка → «Скасувати» → панель (див. `expectDiscardPanel`: обидві кнопки на екрані й доступні; першою —
    /// «Продовжити редагування»: у стовпці вище, у рядку ліворуч) → текст і обидві кнопки цілими словами → «Продовжити
    /// редагування» → панель зникла, вікно «Новий перемикач» з чернеткою на місці.
    @MainActor
    private func expectPanelWholeWordsAndTappable(arguments: [String], size: String,
                                                  file: StaticString = #filePath, line: UInt = #line) throws {
        let app = launchInLightTheme(arguments: arguments)
        app.openAddSwitchScreen(file: file, line: line)
        app.addDraftReminderOnAddSwitchScreen(file: file, line: line)
        app.tapAddSwitchCancel(file: file, line: line)
        expectDiscardPanel(reminderWord: "1 нагадування", in: app, file: file, line: line)
        attach(app.screenshot(), named: "Панель «Скасувати», \(size)")

        let keep = app.addSwitchKeepEditingButton.frame
        let discard = app.addSwitchDiscardButton.frame
        if Self.areStacked(keep, discard) {
            XCTAssertLessThanOrEqual(keep.maxY, discard.minY + layoutTolerance,
                                     "\(size): кнопки стовпцем, але першою йде «Не зберігати» (\(discard)), а не «Продовжити редагування» (\(keep))",
                                     file: file, line: line)
        } else {
            XCTAssertLessThanOrEqual(keep.maxX, discard.minX + layoutTolerance,
                                     "\(size): кнопки в рядок, але ліворуч «Не зберігати» (\(discard)), а не «Продовжити редагування» (\(keep))",
                                     file: file, line: line)
        }

        try expectWholeWords(of: app.addSwitchDiscardMessage, what: "Текст панелі (\(size))", crop: .zero, in: app,
                             file: file, line: line)
        // Усередину від країв кнопки: заокруглення й тло довкола не плутаються з текстом.
        let buttonCrop = CGSize(width: 16, height: 4)
        try expectWholeWords(of: app.addSwitchDiscardButton, what: "«Не зберігати» (\(size))", crop: buttonCrop, in: app,
                             file: file, line: line)
        try expectWholeWords(of: app.addSwitchKeepEditingButton, what: "«Продовжити редагування» (\(size))", crop: buttonCrop,
                             in: app, file: file, line: line)

        app.addSwitchKeepEditingButton.tap()
        XCTAssertTrue(app.addSwitchDiscardPanel.waitForNonExistence(timeout: uiTimeout),
                      "\(size): панель не зникла після «Продовжити редагування»", file: file, line: line)
        XCTAssertTrue(app.addSwitchNameField.exists, "\(size): «Продовжити редагування» закрило вікно «Новий перемикач»",
                      file: file, line: line)
        XCTAssertEqual(app.buttons.matching(identifier: AccessibilityID.reminderRow).count, 1,
                       "\(size): чернетка загубилася після «Продовжити редагування»", file: file, line: line)
    }

    /// Текст елемента (мітка — як на екрані) на одному знімку — цілими словами за якогось одного кегля, накреслення
    /// й кольору тексту (див. опис класу). Елемент має вміщатися на екрані повністю (перевіряє `expectDiscardPanel`).
    /// `crop` — скільки пунктів відрізати від рамки елемента з кожного боку.
    @MainActor
    private func expectWholeWords(of element: XCUIElement, what: String, crop: CGSize, in app: XCUIApplication,
                                  file: StaticString, line: UInt) throws {
        XCTAssertTrue(element.waitForExistence(timeout: uiTimeout), "\(what): немає елемента «\(element.identifier)»", file: file, line: line)
        settle(element, file: file, line: line)
        let text = element.label
        XCTAssertFalse(LargestFont.words(in: text).isEmpty, "\(what): порожня мітка", file: file, line: line)
        let window = app.windows.element(boundBy: 0)
        let screenshot = app.screenshot()
        attach(screenshot, named: what)
        let bitmap = try XCTUnwrap(ScreenshotBitmap(screenshot, pointWidth: window.frame.width)?
                                       .cropped(to: element.frame.insetBy(dx: crop.width, dy: crop.height)),
                                   "\(what): не вдалося прочитати знімок екрана", file: file, line: line)

        // Світлий текст на кнопці-пігулці: тло екрана в заокруглених кутах замінено кольором самої кнопки (зліва
        // посередині висоти).
        let fill = bitmap.color(x: Int(2 * bitmap.scale), y: bitmap.height / 2)
        let variants: [(bitmap: ScreenshotBitmap, isText: (ScreenshotBitmap.RGB) -> Bool)] = [
            (bitmap, WholeWords.isTextPixel),
            (bitmap, Self.isRedTextPixel),
            (bitmap, WholeWords.isLightTextPixel),
            (bitmap.maskedOutsideCapsule(fill: fill), WholeWords.isLightTextPixel),
        ]
        let largest = [UIFont.TextStyle.body, .headline, .title3].map {
            UIFont.preferredFont(forTextStyle: $0,
                                 compatibleWith: UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)).pointSize
        }.max() ?? 53
        let smallest = UIFont.preferredFont(forTextStyle: .subheadline,
                                            compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)).pointSize
        let weights: [UIFont.Weight] = [.regular, .medium, .semibold]
        func words(_ size: CGFloat, _ weight: UIFont.Weight) -> [WholeWords.Word] {
            LargestFont.words(in: text).map { WholeWords.Word(text: $0, font: UIFont.systemFont(ofSize: size, weight: weight)) }
        }
        for size in stride(from: largest, through: smallest, by: -0.5) {
            for weight in weights {
                let words = words(size, weight)
                if variants.contains(where: { WholeWords.match($0.bitmap, words: words, isText: $0.isText).matched }) { return }
            }
        }
        // Для повідомлення — межа панелі: `.body` на accessibility4.
        let capped = UIFont.preferredFont(forTextStyle: .body,
                                          compatibleWith: UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraLarge)).pointSize
        let details = variants.prefix(3).map { WholeWords.match($0.bitmap, words: words(capped, .regular), isText: $0.isText).details }
            .joined(separator: " | ")
        XCTFail("\(what) «\(plainText(text))»: текст не цілими словами за жодного кегля від \(largest) до \(smallest) pt — порване слово, перенос з дефісом чи трикрапка. Для \(capped) pt (темний | червоний | світлий текст): \(details)",
                file: file, line: line)
    }

    /// Кнопки стоять одна під одною: їхні рамки не перетинаються по висоті (у рядок — стоять поруч на одній висоті).
    private static func areStacked(_ a: CGRect, _ b: CGRect) -> Bool {
        discardPanelButtonsAreStacked(a, b)
    }

    /// Насичений червоний піксель — серцевина букви червоного тексту (`Theme.warning`, системний червоний).
    private static func isRedTextPixel(_ color: ScreenshotBitmap.RGB) -> Bool {
        color.r >= 120 && color.r - max(color.g, color.b) >= 80
    }
}
