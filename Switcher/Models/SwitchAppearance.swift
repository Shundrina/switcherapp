import SwiftUI

/// Значок — SF Symbol або власний символ з каталогу ресурсів (`custom.*`). У SwiftData зберігається
/// назвою символу (`rawValue`).
nonisolated struct SwitchIcon: Hashable, Identifiable, CaseIterable, RawRepresentable {
    let rawValue: String
    /// Назва для VoiceOver.
    let title: String

    var id: String { rawValue }

    private init(_ rawValue: String, _ title: String) {
        self.rawValue = rawValue
        self.title = title
    }

    init?(rawValue: String) {
        guard let icon = Self.byRawValue[rawValue] else { return nil }
        self = icon
    }

    /// Старі записи: емодзі з емодзі-версії й назви case першого enum зі SF Symbols.
    init?(legacyName: String) {
        guard let name = Self.legacyNames[legacyName] else { return nil }
        self.init(rawValue: name)
    }

    /// Власні символи — Symbol Image Set у `Assets.xcassets`, решта — системні SF Symbols.
    var isCustom: Bool { rawValue.hasPrefix("custom.") }

    var image: Image {
        isCustom ? Image(rawValue) : Image(systemName: rawValue)
    }

    /// Великі прямокутні символи (техніка, двері, вікно) на 15 % менші: інакше виглядають важчими за решту.
    var opticalScale: CGFloat {
        Self.opticallyReduced.contains(rawValue) ? 0.85 : 1
    }

    static let check = SwitchIcon("checkmark", "Позначка")

    static let featured: [SwitchIcon] = [check.rawValue, "flame", "lock", "pill", "powerplug", "leaf", "drop"]
        .compactMap(SwitchIcon.init(rawValue:))

    /// Кожен значок — лише в одному розділі.
    static let sections: [SwitchIconSection] = [
        SwitchIconSection(title: "Дім", icons: [
            SwitchIcon("house", "Дім"), SwitchIcon("key", "Ключ"), SwitchIcon("lock", "Замок"),
            SwitchIcon("door.left.hand.closed", "Двері"), SwitchIcon("window.vertical.closed", "Вікно"),
            SwitchIcon("lightbulb", "Лампочка"), SwitchIcon("bathtub", "Ванна"), SwitchIcon("shower", "Душ"),
            SwitchIcon("washer", "Прання"), SwitchIcon("custom.broom", "Віник"), SwitchIcon("trash", "Смітник"),
            SwitchIcon("bed.double", "Ліжко"), SwitchIcon("spigot", "Кран"),
            SwitchIcon("air.conditioner.horizontal", "Кондиціонер"), SwitchIcon("heater.vertical", "Обігрівач"),
            SwitchIcon("fan", "Вентилятор"), SwitchIcon("door.garage.closed", "Гараж")
        ]),
        SwitchIconSection(title: "Кухня", icons: [
            SwitchIcon("flame", "Вогонь"), SwitchIcon("custom.kettle", "Чайник"), SwitchIcon("stove", "Плита"),
            SwitchIcon("oven", "Духовка"), SwitchIcon("frying.pan", "Сковорідка"), SwitchIcon("cup.and.saucer", "Кава"),
            SwitchIcon("fork.knife", "Їжа"), SwitchIcon("snowflake", "Лід"), SwitchIcon("refrigerator", "Холодильник"),
            SwitchIcon("dishwasher", "Посудомийка")
        ]),
        SwitchIconSection(title: "Техніка", icons: [
            SwitchIcon("powerplug", "Живлення"), SwitchIcon("iphone", "Телефон"), SwitchIcon("laptopcomputer", "Ноутбук"),
            SwitchIcon("battery.25", "Заряд"), SwitchIcon("tv", "Телевізор"), SwitchIcon("headphones", "Навушники"),
            SwitchIcon("camera", "Фотоапарат")
        ]),
        SwitchIconSection(title: "Здоров'я", icons: [
            SwitchIcon("pill", "Ліки"), SwitchIcon("syringe", "Шприц"), SwitchIcon("bandage", "Пластир"),
            SwitchIcon("drop", "Крапля"), SwitchIcon("custom.tooth", "Зуб"), SwitchIcon("figure.run", "Біг"),
            SwitchIcon("figure.mind.and.body", "Медитація"), SwitchIcon("moon.zzz", "Сон"),
            SwitchIcon("stethoscope", "Стетоскоп"), SwitchIcon("custom.donut", "Пончик")
        ]),
        SwitchIconSection(title: "Рослини й тварини", icons: [
            SwitchIcon("leaf", "Рослина"), SwitchIcon("camera.macro", "Квітка"), SwitchIcon("dog", "Собака"),
            SwitchIcon("cat", "Кіт"), SwitchIcon("fish", "Риба"), SwitchIcon("bird", "Пташка")
        ]),
        SwitchIconSection(title: "Справи", icons: [
            check, SwitchIcon("calendar", "Календар"), SwitchIcon("alarm", "Будильник"), SwitchIcon("bell", "Дзвоник"),
            SwitchIcon("shippingbox", "Посилка"), SwitchIcon("banknote", "Гроші"), SwitchIcon("car", "Автомобіль"),
            SwitchIcon("bicycle", "Велосипед"), SwitchIcon("envelope", "Лист"), SwitchIcon("cart", "Покупки")
        ])
    ]

    static let allCases = sections.flatMap(\.icons)

    private static let byRawValue = Dictionary(uniqueKeysWithValues: allCases.map { ($0.rawValue, $0) })

    private static let opticallyReduced: Set<String> = [
        "iphone", "laptopcomputer", "tv", "door.left.hand.closed", "window.vertical.closed", "refrigerator", "washer",
        "stove", "oven", "dishwasher", "door.garage.closed", "air.conditioner.horizontal", "heater.vertical"
    ]

    /// Старе значення → назва символу. Емодзі, що за замовчуванням показуються як текст, записано
    /// з варіантним селектором U+FE0F — так їх зберігала емодзі-версія. 🥛 «Молоко» тепер «Покупки»,
    /// 🌵 «Кактус» — «Рослина».
    private static let legacyNames: [String: String] = [
        // Перша версія: назви case enum зі SF Symbols.
        "power": "powerplug", "clock": "alarm", "check": "checkmark",
        // Емодзі-версія.
        "\u{2714}\u{FE0F}": "checkmark", "🔥": "flame", "🔒": "lock", "💊": "pill", "🔌": "powerplug", "🪴": "leaf",
        "💧": "drop",
        "🏠": "house", "🔑": "key", "🚪": "door.left.hand.closed", "🪟": "window.vertical.closed", "💡": "lightbulb",
        "🛁": "bathtub", "🚿": "shower", "🧺": "washer", "🧹": "custom.broom", "\u{1F5D1}\u{FE0F}": "trash",
        "\u{1F6CF}\u{FE0F}": "bed.double",
        "🍳": "frying.pan", "☕": "cup.and.saucer", "🫖": "custom.kettle", "🧊": "snowflake",
        "\u{1F37D}\u{FE0F}": "fork.knife", "🥛": "cart",
        "📱": "iphone", "💻": "laptopcomputer", "🔋": "battery.25", "📺": "tv", "🎧": "headphones", "📷": "camera",
        "🦷": "custom.tooth", "🏃": "figure.run", "🧘": "figure.mind.and.body", "😴": "moon.zzz", "🩺": "stethoscope",
        "🍩": "custom.donut",
        "🌵": "leaf", "🌻": "camera.macro", "🐕": "dog", "🐈": "cat", "🐟": "fish", "🐦": "bird",
        "📅": "calendar", "⏰": "alarm", "🔔": "bell", "📦": "shippingbox", "💸": "banknote", "🚗": "car",
        "🚲": "bicycle", "\u{2709}\u{FE0F}": "envelope", "🛒": "cart"
    ]

    /// Восьма комірка сітки: `nil` — «…», поки вибрано один з основних; інакше — сам вибраний значок.
    static func moreCellIcon(for selection: SwitchIcon) -> SwitchIcon? {
        featured.contains(selection) ? nil : selection
    }
}

nonisolated struct SwitchIconSection: Identifiable {
    let title: String
    let icons: [SwitchIcon]

    var id: String { title }
}

/// Усі кольори достатньо світлі для темного тексту (`Theme.onTone`).
nonisolated enum SwitchTone: String, CaseIterable, Identifiable {
    case amber, coral, mint, sky, lilac, pink

    var id: String { rawValue }

    var color: Color { Color(hex: hex) }

    var title: String {
        switch self {
        case .amber: "Бурштин"
        case .coral: "Корал"
        case .mint: "М'ята"
        case .sky: "Небо"
        case .lilac: "Бузок"
        case .pink: "Рожевий"
        }
    }
}

/// Колір значка й тло під ним.
nonisolated struct IconColors {
    let symbol: Color
    let background: Color
}

// Значок забарвлено в колір свого перемикача (варіант Б, `design/icons-variants.html`).
nonisolated extension SwitchTone {
    /// Кружечок зі значком (рядок списку, картка перемикача, картка-підсумок у вікні правила). Вимкнений:
    /// у світлій темі — темний відтінок на блідому кружечку, у темній — сам колір на приглушеному.
    /// Увімкнений — темний відтінок на білому напівпрозорому кружечку поверх кольорової картки.
    func iconColors(isOn: Bool) -> IconColors {
        isOn
            ? IconColors(symbol: Color(hex: deep), background: Theme.bubbleOnTone)
            : IconColors(symbol: symbolColor, background: Color(light: pastel.light, dark: pastel.dark))
    }

    /// Комірка сітки вибору значка: невибрана — значок як на вимкненому кружечку на тлі `surface`,
    /// вибрана — `onTone` на самому кольорі.
    func iconCellColors(isSelected: Bool) -> IconColors {
        isSelected
            ? IconColors(symbol: Theme.onTone, background: color)
            : IconColors(symbol: symbolColor, background: Theme.surface)
    }

    private var symbolColor: Color { Color(light: deep, dark: hex) }

    fileprivate var hex: UInt32 {
        switch self {
        case .amber: 0xFFC83D
        case .coral: 0xFF8F70
        case .mint: 0x5FD9A0
        case .sky: 0x6FB6FF
        case .lilac: 0xB9A2FF
        case .pink: 0xFF9AD0
        }
    }

    /// Темний відтінок: не менше 4,5:1 на блідому кружечку й на білому.
    private var deep: UInt32 {
        switch self {
        case .amber: 0x8A5B00
        case .coral: 0xA8381A
        case .mint: 0x1E7A50
        case .sky: 0x1D5FA8
        case .lilac: 0x5B3FB8
        case .pink: 0xA8306E
        }
    }

    private var pastel: (light: UInt32, dark: UInt32) {
        switch self {
        case .amber: (0xFFF1C9, 0x49402A)
        case .coral: (0xFFE3DA, 0x493533)
        case .mint: (0xD7F6E7, 0x29433D)
        case .sky: (0xDCEDFF, 0x2C3C50)
        case .lilac: (0xEEE8FF, 0x3B3850)
        case .pink: (0xFFE4F2, 0x493746)
        }
    }
}
