import Foundation
import SwiftData
import Testing
import UIKit
@testable import Switcher

// Спокійніші значки (варіант Б, рішення 2026-12-09): значок — SF Symbol або один з 4 власних символів
// (`custom.*`), зберігається за назвою символу англійською. Специфікація — `design/icons-variants.html`
// (`SYM_SECTIONS`, `SYM_FEATURED`, `FULLMAP`, `OPTICAL`) і розділ «Спокійніші значки» в `BACKLOG.md`.

/// Розділи екрана «Усі значки»: назва розділу й значки (назва символу, назва для VoiceOver) — рівно `SYM_SECTIONS`.
private let expectedSections: [(title: String, icons: [(name: String, title: String)])] = [
    ("Дім", [
        ("house", "Дім"), ("key", "Ключ"), ("lock", "Замок"), ("door.left.hand.closed", "Двері"),
        ("window.vertical.closed", "Вікно"), ("lightbulb", "Лампочка"), ("bathtub", "Ванна"), ("shower", "Душ"),
        ("washer", "Прання"), ("custom.broom", "Віник"), ("trash", "Смітник"), ("bed.double", "Ліжко"),
        ("spigot", "Кран"), ("air.conditioner.horizontal", "Кондиціонер"), ("heater.vertical", "Обігрівач"),
        ("fan", "Вентилятор"), ("door.garage.closed", "Гараж")
    ]),
    ("Кухня", [
        ("flame", "Вогонь"), ("custom.kettle", "Чайник"), ("stove", "Плита"), ("oven", "Духовка"),
        ("frying.pan", "Сковорідка"), ("cup.and.saucer", "Кава"), ("fork.knife", "Їжа"), ("snowflake", "Лід"),
        ("refrigerator", "Холодильник"), ("dishwasher", "Посудомийка")
    ]),
    ("Техніка", [
        ("powerplug", "Живлення"), ("iphone", "Телефон"), ("laptopcomputer", "Ноутбук"), ("battery.25", "Заряд"),
        ("tv", "Телевізор"), ("headphones", "Навушники"), ("camera", "Фотоапарат")
    ]),
    ("Здоров'я", [
        ("pill", "Ліки"), ("syringe", "Шприц"), ("bandage", "Пластир"), ("drop", "Крапля"), ("custom.tooth", "Зуб"),
        ("figure.run", "Біг"), ("figure.mind.and.body", "Медитація"), ("moon.zzz", "Сон"),
        ("stethoscope", "Стетоскоп"), ("custom.donut", "Пончик")
    ]),
    ("Рослини й тварини", [
        ("leaf", "Рослина"), ("camera.macro", "Квітка"), ("dog", "Собака"), ("cat", "Кіт"), ("fish", "Риба"),
        ("bird", "Пташка")
    ]),
    ("Справи", [
        ("checkmark", "Позначка"), ("calendar", "Календар"), ("alarm", "Будильник"), ("bell", "Дзвоник"),
        ("shippingbox", "Посилка"), ("banknote", "Гроші"), ("car", "Автомобіль"), ("bicycle", "Велосипед"),
        ("envelope", "Лист"), ("cart", "Покупки")
    ])
]

/// Власні символи (Symbol Image Set у каталозі ресурсів), вибрані начерки: пончик c, чайник b, зуб b, віник c.
private let customNames: Set<String> = ["custom.donut", "custom.kettle", "custom.tooth", "custom.broom"]

/// Великі прямокутні символи на 15 % менші (`OPTICAL` у макеті — лише ті, що є в наборі).
private let opticallyReduced: Set<String> = [
    "iphone", "laptopcomputer", "tv", "door.left.hand.closed", "window.vertical.closed", "refrigerator", "washer",
    "stove", "oven", "dishwasher", "door.garage.closed", "air.conditioner.horizontal", "heater.vertical"
]

/// Значок за назвою символу з набору застосунку.
private func icon(_ name: String) throws -> SwitchIcon {
    try #require(SwitchIcon(rawValue: name), "Немає значка «\(name)» у наборі")
}

/// Набір значків: сім основних для сітки й розділи екрана «Усі значки».
@MainActor
struct SwitchIconCatalogTests {
    @Test func featuredIconsInGridOrder() {
        #expect(SwitchIcon.featured.map(\.rawValue) == ["checkmark", "flame", "lock", "pill", "powerplug", "leaf", "drop"])
    }

    @Test func sectionTitlesInOrder() {
        #expect(SwitchIcon.sections.map(\.title) == expectedSections.map(\.title))
    }

    @Test func sectionSymbolsInOrder() {
        #expect(SwitchIcon.sections.map { $0.icons.map(\.rawValue) } == expectedSections.map { $0.icons.map(\.name) })
    }

    /// Назви для VoiceOver — українські, з макета (зокрема перейменовані під малюнок: «Рослина», «Квітка»,
    /// «Їжа», «Заряд»).
    @Test func voiceOverTitlesInOrder() {
        #expect(SwitchIcon.sections.map { $0.icons.map(\.title) } == expectedSections.map { $0.icons.map(\.title) })
    }

    /// `allCases` — усі 60 значків у порядку розділів.
    @Test func allCasesAreSectionsInOrder() {
        #expect(SwitchIcon.allCases == SwitchIcon.sections.flatMap(\.icons))
        #expect(SwitchIcon.allCases.count == 60)
    }

    @Test func catalogHasNoDuplicates() {
        let raw = SwitchIcon.allCases.map(\.rawValue)
        #expect(Set(raw).count == raw.count)
        #expect(Set(SwitchIcon.featured).count == SwitchIcon.featured.count)
    }

    /// Прибрані 🥛 «Молоко» й 🌵 «Кактус», замінені перші спроби (губи, торт, бульбашки, кухоль, пляшка,
    /// дерево, повна батарея, варильна поверхня) — у наборі їх немає.
    @Test(arguments: ["waterbottle", "tree", "mouth", "birthday.cake", "bubbles.and.sparkles", "mug",
                      "battery.100", "cooktop", "window.casement", "pills"])
    func replacedSymbolIsNotInCatalog(name: String) {
        #expect(SwitchIcon(rawValue: name) == nil, "«\(name)» не має бути в наборі")
        #expect(!SwitchIcon.allCases.map(\.rawValue).contains(name))
    }

    @Test(arguments: SwitchIcon.featured)
    func featuredIconIsInCatalog(icon: SwitchIcon) {
        #expect(SwitchIcon.allCases.contains(icon), "Основного «\(icon.rawValue)» немає в «Усіх значках»")
    }

    @Test func defaultIconIsCheckmark() {
        #expect(SwitchIcon.check.rawValue == "checkmark")
        #expect(SwitchIcon.check.title == "Позначка")
        #expect(SwitchIcon.featured.first == .check)
    }

    @Test(arguments: SwitchIcon.allCases)
    func iconRoundTripsThroughRawValue(icon: SwitchIcon) {
        #expect(SwitchIcon(rawValue: icon.rawValue) == icon)
    }

    /// Рівно 4 власні символи, з назвами `custom.<що>`; решта — системні SF Symbols.
    @Test func customSymbolsAreExactlyTheFourDrawnOnes() {
        let custom = SwitchIcon.allCases.map(\.rawValue).filter { $0.hasPrefix("custom.") }
        #expect(Set(custom) == customNames)
        #expect(custom.count == 4)
    }

    // Оптичне вирівнювання ваги: великі прямокутні символи на 15 % менші, решта — як є.
    @Test(arguments: SwitchIcon.allCases)
    func opticalScaleReducesOnlyRectangularSymbols(icon: SwitchIcon) {
        let expected = opticallyReduced.contains(icon.rawValue) ? 0.85 : 1.0
        #expect(Double(icon.opticalScale) == expected, "«\(icon.rawValue)»")
    }

    @Test func opticallyReducedSymbolsAreAllInCatalog() {
        #expect(opticallyReduced.isSubset(of: Set(SwitchIcon.allCases.map(\.rawValue))))
    }

    // Восьма комірка сітки: «…» (nil), поки вибрано одне з основних; інакше — сам вибраний значок.
    @Test(arguments: SwitchIcon.featured)
    func moreCellShowsEllipsisWhenFeaturedIsSelected(selection: SwitchIcon) {
        #expect(SwitchIcon.moreCellIcon(for: selection) == nil)
    }

    @Test(arguments: SwitchIcon.allCases.filter { !SwitchIcon.featured.contains($0) })
    func moreCellShowsSelectedIconOutsideFeatured(selection: SwitchIcon) {
        #expect(SwitchIcon.moreCellIcon(for: selection) == selection)
    }
}

/// Значки реально малюються: системні символи є в SF Symbols і доступні з iOS 18 (мінімальна версія
/// застосунку), власні — у каталозі ресурсів застосунку як символи (Symbol Image Set).
@MainActor
struct SwitchIconImageTests {
    @Test(arguments: SwitchIcon.allCases.filter { !$0.rawValue.hasPrefix("custom.") })
    func systemSymbolExists(icon: SwitchIcon) {
        #expect(UIImage(systemName: icon.rawValue) != nil, "Немає SF Symbol «\(icon.rawValue)»")
    }

    @Test(arguments: SwitchIcon.allCases.filter { $0.rawValue.hasPrefix("custom.") })
    func customSymbolIsInAssetCatalog(icon: SwitchIcon) throws {
        let image = try #require(UIImage(named: icon.rawValue), "Немає «\(icon.rawValue)» у каталозі ресурсів")
        #expect(image.isSymbolImage, "«\(icon.rawValue)» — не символ (Symbol Image Set), а звичайна картинка")
    }

    /// Мінімальна iOS кожного системного символу — не новіша за 18.0. Таблиця доступності — у системному
    /// `CoreGlyphs.bundle` (`name_availability.plist`: символ → рік випуску → версія iOS).
    @Test func systemSymbolsAreAvailableOnIOS18() throws {
        let availability = try SymbolAvailability.load()
        for icon in SwitchIcon.allCases where !icon.rawValue.hasPrefix("custom.") {
            let found = availability.iOSVersion(of: icon.rawValue)
            let version = try #require(found, "Немає «\(icon.rawValue)» у таблиці доступності SF Symbols")
            #expect(version.compare("18.0", options: .numeric) != .orderedDescending,
                    "«\(icon.rawValue)» є лише з iOS \(version)")
        }
    }
}

/// Таблиця доступності SF Symbols із системного `CoreGlyphs.bundle`.
private struct SymbolAvailability {
    let symbols: [String: String]
    let releases: [String: [String: String]]

    static func load() throws -> SymbolAvailability {
        let path = "/System/Library/CoreServices/CoreGlyphs.bundle/Contents/Resources/name_availability.plist"
        let roots = [ProcessInfo.processInfo.environment["IPHONE_SIMULATOR_ROOT"], ""].compactMap { $0 }
        let data = try #require(roots.lazy.compactMap { FileManager.default.contents(atPath: $0 + path) }.first,
                                "Не знайдено name_availability.plist у CoreGlyphs.bundle")
        let plist = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        return SymbolAvailability(
            symbols: try #require(plist["symbols"] as? [String: String]),
            releases: try #require(plist["year_to_release"] as? [String: [String: String]])
        )
    }

    func iOSVersion(of name: String) -> String? {
        symbols[name].flatMap { releases[$0]?["iOS"] }
    }
}

// Емодзі з текстовим представленням за замовчуванням записано через екранування, щоб варіантний
// селектор U+FE0F було видно в коді: саме так їх зберігала емодзі-версія застосунку.
private let check = "\u{2714}\u{FE0F}"       // ✔️
private let wastebasket = "\u{1F5D1}\u{FE0F}" // 🗑️
private let bed = "\u{1F6CF}\u{FE0F}"         // 🛏️
private let plate = "\u{1F37D}\u{FE0F}"       // 🍽️
private let envelope = "\u{2709}\u{FE0F}"     // ✉️

/// Повна відповідність старих емодзі новим назвам — рівно `FULLMAP` з макета (51 емодзі).
private let emojiMigration: [(emoji: String, name: String)] = [
    (check, "checkmark"), ("🔥", "flame"), ("🔒", "lock"), ("💊", "pill"), ("🔌", "powerplug"), ("🪴", "leaf"),
    ("💧", "drop"),
    ("🏠", "house"), ("🔑", "key"), ("🚪", "door.left.hand.closed"), ("🪟", "window.vertical.closed"),
    ("💡", "lightbulb"), ("🛁", "bathtub"), ("🚿", "shower"), ("🧺", "washer"), ("🧹", "custom.broom"),
    (wastebasket, "trash"), (bed, "bed.double"),
    ("🍳", "frying.pan"), ("☕", "cup.and.saucer"), ("🫖", "custom.kettle"), ("🧊", "snowflake"),
    (plate, "fork.knife"), ("🥛", "cart"),
    ("📱", "iphone"), ("💻", "laptopcomputer"), ("🔋", "battery.25"), ("📺", "tv"), ("🎧", "headphones"),
    ("📷", "camera"),
    ("🦷", "custom.tooth"), ("🏃", "figure.run"), ("🧘", "figure.mind.and.body"), ("😴", "moon.zzz"),
    ("🩺", "stethoscope"), ("🍩", "custom.donut"),
    ("🌵", "leaf"), ("🌻", "camera.macro"), ("🐕", "dog"), ("🐈", "cat"), ("🐟", "fish"), ("🐦", "bird"),
    ("📅", "calendar"), ("⏰", "alarm"), ("🔔", "bell"), ("📦", "shippingbox"), ("💸", "banknote"), ("🚗", "car"),
    ("🚲", "bicycle"), (envelope, "envelope"), ("🛒", "cart")
]

/// Значок у моделі: зберігається назвою символу; старі записи (емодзі й назви SF Symbols з першої версії)
/// читаються як відповідні нові значки, нічого не губиться.
@MainActor
struct SwitchIconStorageTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
    }

    private func makeItem(name: String = "Полила квіти") -> SwitchItem {
        let item = SwitchItem(name: name)
        context.insert(item)
        return item
    }

    /// Збережене значення, прочитане з нового контексту (як після перезапуску застосунку).
    private func reloaded() throws -> SwitchItem {
        try #require(try ModelContext(container).fetch(FetchDescriptor<SwitchItem>()).first)
    }

    @Test func newItemDefaultsToCheckmark() {
        let item = makeItem()

        #expect(item.icon == .check)
        #expect(item.iconRaw == "checkmark")
    }

    @Test func migrationCoversEveryOldEmoji() {
        #expect(emojiMigration.count == 51)
        #expect(Set(emojiMigration.map(\.emoji)).count == 51)
    }

    // Записи емодзі-версії: кожне з 51 емодзі читається як новий значок за `FULLMAP`
    // (🥛 → «Покупки», 🌵 → «Рослина», 🦷 🍩 🧹 🫖 → власні символи).
    @Test(arguments: emojiMigration.map { [$0.emoji, $0.name] })
    func oldEmojiReadsAsSymbol(pair: [String]) throws {
        let (emoji, name) = (pair[0], pair[1])
        let item = makeItem()
        item.iconRaw = emoji
        try context.save()

        #expect(item.icon.rawValue == name, "«\(emoji)»")
        #expect(try reloaded().icon.rawValue == name, "«\(emoji)» після перезапуску")
    }

    // Записи першої версії (назви case старого enum зі SF Symbols), які раніше переводилися в емодзі.
    @Test(arguments: [
        ("drop", "drop"), ("flame", "flame"), ("lock", "lock"), ("pill", "pill"),
        ("power", "powerplug"), ("bell", "bell"), ("clock", "alarm"), ("check", "checkmark")
    ])
    func firstVersionNameReadsAsSymbol(legacy: String, name: String) throws {
        let item = makeItem()
        item.iconRaw = legacy
        try context.save()

        #expect(item.icon.rawValue == name, "«\(legacy)»")
        #expect(try reloaded().icon.rawValue == name, "«\(legacy)» після перезапуску")
    }

    // Невідоме значення (зокрема прибрані символи першої спроби й назви начерків) — «Позначка».
    @Test(arguments: ["rocket", "", "Check", "Flame", "✅", "\u{2714}", "waterbottle", "mouth", "cooktop",
                      "custom.kettle.b", "custom"])
    func unknownStoredIconReadsAsCheckmark(raw: String) {
        let item = makeItem()
        item.iconRaw = raw

        #expect(item.icon == .check)
    }

    @Test func newIconIsStoredAsSymbolName() throws {
        let item = SwitchItem(name: "Прання", icon: try icon("washer"), tone: .sky)
        context.insert(item)
        #expect(item.iconRaw == "washer")

        item.icon = try icon("custom.kettle")
        #expect(item.iconRaw == "custom.kettle")
        try context.save()

        let stored = try reloaded()
        #expect(stored.iconRaw == "custom.kettle")
        #expect(stored.icon == (try icon("custom.kettle")))
    }

    /// Вибір нового значка на старому записі перезаписує емодзі назвою символу.
    @Test func choosingIconOnOldRecordStoresSymbolName() throws {
        let item = makeItem()
        item.iconRaw = "🔥"
        item.icon = try icon("bell")
        try context.save()

        #expect(try reloaded().iconRaw == "bell")
    }

    @Test(arguments: SwitchIcon.allCases)
    func everyCatalogIconSurvivesStorage(icon: SwitchIcon) {
        let item = makeItem()
        item.icon = icon

        #expect(item.iconRaw == icon.rawValue)
        #expect(item.icon == icon)
    }
}
