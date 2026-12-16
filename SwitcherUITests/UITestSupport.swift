import XCTest

/// Аргументи запуску тестового режиму застосунку.
enum LaunchArgument {
    /// Сховище лише в пам'яті (порожнє на кожному запуску), онбординг пропущено без запису в UserDefaults.
    static let uiTesting = "-UITesting"
    /// Разом з `uiTesting`: онбординг показано незалежно від збереженого прапорця.
    static let showOnboarding = "-UITestingShowOnboarding"
    /// Разом з `uiTesting`: дозвіл на сповіщення відмовлено (системне вікно не показується).
    static let notificationsDenied = "-UITestingNotificationsDenied"
    /// Разом з `uiTesting`: дозвіл на сповіщення надано (як і за замовчуванням у тестовому режимі).
    static let notificationsAllowed = "-UITestingNotificationsAllowed"
    /// Разом з `uiTesting`: перед показом екранів стерти збережений стан перемикача-картинки в порожньому
    /// стані (ключ у UserDefaults), тож він як на першому запуску — увімкнений. Без цього аргументу стан
    /// береться збережений (так перевіряється збереження між запусками).
    static let resetEmptyStateToggle = "-UITestingResetEmptyStateToggle"
    /// Разом з `uiTesting`, наступним аргументом — назва перемикача: щоразу, коли застосунок повертається з фону
    /// (сцена `.background` → `.active`), він поводиться так, ніби натиснули сповіщення нагадування цього
    /// перемикача (той самий шлях, що натискання в делегаті сповіщень). Немає перемикача з такою назвою —
    /// як натискання сповіщення вже видаленого перемикача.
    static let notificationTapOnActivate = "-UITestingNotificationTapOnActivate"
    /// Разом з `uiTesting`: дозволу на сповіщення ще не питали (`notDetermined`); перший запит дозволу «відповідає»
    /// «Дозволити» — без системного вікна, далі дозвіл є. Так тести бачать, у який момент застосунок питає.
    static let notificationsAskAllows = "-UITestingNotificationsAskAllows"
    /// Разом з `uiTesting`: дозволу ще не питали; перший запит «відповідає» «Не дозволяти», далі дозвіл відмовлено.
    static let notificationsAskDenies = "-UITestingNotificationsAskDenies"
}

/// Ідентифікатори доступності, на які спираються екранні тести.
enum AccessibilityID {
    // Список (ContentView)
    static let addSwitchButton = "addSwitchButton"
    static let switchRowOpenButton = "switchRowOpenButton"
    static let switchRowToggle = "switchRowToggle"
    /// Картинка-перемикач у порожньому стані списку (поки немає жодного перемикача): справжній перемикач
    /// (`value` "1"/"0"), стан у UserDefaults, нічого не додає й не пише в історію.
    static let emptyStateToggle = "emptyStateToggle"
    /// Заголовок «Перемикачі» вгорі головного екрана (і порожнього, і зі списком) — напис (`staticText`).
    static let mainTitle = "mainTitle"
    /// «Поки що жодного перемикача» в порожньому стані — напис.
    static let emptyStateTitle = "emptyStateTitle"
    /// Опис під ним («Додайте перший — наприклад, …») — напис.
    static let emptyStateMessage = "emptyStateMessage"
    /// Кнопка-пігулка «Додати перемикач» у порожньому стані (не «+» у заголовку, хоча мітка та сама);
    /// рамка кнопки — сама пігулка.
    static let emptyStateAddButton = "emptyStateAddButton"
    /// Дата над заголовком («СЕРЕДА, 9 ГРУДНЯ») — напис (`staticText`), і на порожньому екрані, і над списком.
    static let mainDate = "mainDate"
    // Додавання (AddSwitchView)
    static let addSwitchNameField = "addSwitchNameField"
    static let addSwitchNameCounter = "addSwitchNameCounter"
    static let addSwitchSaveButton = "addSwitchSaveButton"
    static let addSwitchCancelButton = "addSwitchCancelButton"
    static let addSwitchNoteField = "addSwitchNoteField"
    static let addSwitchNoteCounter = "addSwitchNoteCounter"
    /// Видима рамка поля «Примітка» (заокруглений прямокутник навколо поля) — один елемент на всю рамку.
    static let addSwitchNoteFrame = "addSwitchNoteFrame"
    // Розділ «Нагадування» у вікні «Новий перемикач» (після «Значок», перед «Вигляд у списку»): кнопка
    // «Додати нагадування» — `addReminderButton`, рядки чернеток — `reminderRow` (ті самі, що на екрані перемикача).
    /// Речення під кнопкою, поки чернеток немає: «Необов'язково. Нагадаю, якщо забудете перемкнути.» (напис).
    static let addSwitchRemindersNote = "addSwitchRemindersNote"
    /// Рядок під чернетками (лише коли дозвіл є і разову картку-підказку не закрили): «Затисніть сповіщення, щоб
    /// побачити кнопки «Перемкнути» і «Нагадати через N».» (напис; N — з першої чернетки).
    static let addSwitchActionsHint = "addSwitchActionsHint"
    /// Розділ «Вигляд у списку» — заголовок і картка-зразок разом (контейнер, `.accessibilityElement(children: .contain)`;
    /// сама картка для VoiceOver схована). На розмірах доступності розділу немає.
    static let addSwitchPreview = "addSwitchPreview"
    /// Своя панель «Скасувати» з чернетками — невеликий аркуш знизу поверх вікна «Новий перемикач» (контейнер,
    /// `.accessibilityElement(children: .contain)`), замість системного `confirmationDialog`. Свайп униз по ній —
    /// як «Продовжити редагування». Без чернеток панелі немає: «Скасувати» закриває вікно одразу.
    static let addSwitchDiscardPanel = "addSwitchDiscardPanel"
    /// Текст панелі «Перемикач і N нагадування/нагадувань не збережуться.» (напис усередині панелі).
    static let addSwitchDiscardMessage = "addSwitchDiscardMessage"
    /// Червона кнопка панелі «Не зберігати»: закриває все без збереження.
    static let addSwitchDiscardButton = "addSwitchDiscardButton"
    /// Кнопка панелі «Продовжити редагування»: закриває лише панель.
    static let addSwitchKeepEditingButton = "addSwitchKeepEditingButton"
    /// Та сама панель «Скасувати» у вікні правила, коли в ньому є незбережені зміни (рішення 2026-12-14): аркуш знизу
    /// поверх вікна правила (контейнер). Без змін панелі немає: «Скасувати» закриває вікно правила одразу.
    static let reminderDiscardPanel = "reminderDiscardPanel"
    /// Текст панелі правила (напис усередині панелі): «Нове нагадування не збережеться.» для нового правила, «Зміни в
    /// нагадуванні не збережуться.» для наявного (зокрема вже доданої чернетки в «Новий перемикач»).
    static let reminderDiscardMessage = "reminderDiscardMessage"
    /// Червона «Не зберігати» панелі правила: закриває вікно правила без збереження.
    static let reminderDiscardButton = "reminderDiscardButton"
    /// «Продовжити редагування» панелі правила: закриває лише панель.
    static let reminderKeepEditingButton = "reminderKeepEditingButton"
    // Екран перемикача (SwitchHistoryView)
    static let switchNameButton = "switchNameButton"
    static let switchNameEditField = "switchNameEditField"
    static let switchNameEditCounter = "switchNameEditCounter"
    /// Примітка в картці: кнопка з текстом примітки або, якщо її немає, «Додати примітку».
    static let switchNoteButton = "switchNoteButton"
    static let switchNoteEditField = "switchNoteEditField"
    static let switchNoteEditCounter = "switchNoteEditCounter"
    /// Кнопка «Готово» на панелі над клавіатурою, коли редагується примітка (обидва екрани).
    static let noteKeyboardDoneButton = "noteKeyboardDoneButton"
    static let historyEmptyText = "historyEmptyText"
    static let historyEvent = "historyEvent"
    /// Великий перемикач у картці екрана перемикача.
    static let switchScreenToggle = "switchScreenToggle"
    /// Червона кнопка «Видалити перемикач» унизу екрана перемикача, після історії (мітка для VoiceOver —
    /// «Видалити перемикач»). Показує те саме підтвердження, що й «Видалити» при свайпі в списку.
    static let deleteSwitchButton = "deleteSwitchButton"
    // Розділ «Нагадування» на екрані перемикача
    static let addReminderButton = "addReminderButton"
    /// Рядок правила (кнопка, мітка — текст рядка, наприклад «Через 30 хв, коли увімкнено · 2 рази кожні 10 хв»).
    static let reminderRow = "reminderRow"
    /// Старий напис «Сповіщення вимкнено» під карткою правил — прибрано (гілка «Дозвіл і підказки»): замість нього
    /// картка `notificationsDisabledCard`. Тести перевіряють, що його більше немає.
    static let notificationsDisabledNotice = "notificationsDisabledNotice"
    /// Стара кнопка «Відкрити Параметри» під тим написом — теж прибрано.
    static let openNotificationSettingsButton = "openNotificationSettingsButton"
    // Картка «Сповіщення вимкнено» (лише коли дозвіл відмовлено): на головному — першим рядком списку, якщо хоч
    // в одного перемикача є правило; на екрані перемикача — над правилами, якщо в нього є правила.
    /// Уся картка — контейнер (`.accessibilityElement(children: .contain)`), щоб тести бачили її межі.
    static let notificationsDisabledCard = "notificationsDisabledCard"
    /// Заголовок «Нагадування не прийдуть».
    static let notificationsDisabledCardTitle = "notificationsDisabledCardTitle"
    /// Текст «Сповіщення для Switcher вимкнено в Параметрах.»
    static let notificationsDisabledCardMessage = "notificationsDisabledCardMessage"
    /// Кнопка «Відкрити Параметри».
    static let notificationsDisabledCardSettingsButton = "notificationsDisabledCardSettingsButton"
    /// Кнопка «Не зараз» — лише на головному.
    static let notificationsDisabledCardNotNowButton = "notificationsDisabledCardNotNowButton"
    // Разова картка-підказка про кнопки сповіщення на екрані перемикача під правилами (лише коли дозвіл є).
    /// Уся картка — контейнер (`.accessibilityElement(children: .contain)`).
    static let notificationActionsHintCard = "notificationActionsHintCard"
    /// Заголовок «Перемикайте просто зі сповіщення».
    static let notificationActionsHintTitle = "notificationActionsHintTitle"
    /// Текст «Затисніть сповіщення — з'являться кнопки «Перемкнути» і «Нагадати через N».»
    static let notificationActionsHintMessage = "notificationActionsHintMessage"
    /// Кнопка «Зрозуміло».
    static let notificationActionsHintDismissButton = "notificationActionsHintDismissButton"
    // Вікно правила (аркуш знизу)
    static let reminderEditorCancelButton = "reminderEditorCancelButton"
    static let reminderEditorSaveButton = "reminderEditorSaveButton"
    /// «Коли»: кнопка умови `condition` — `"reminderConditionOption_" + ReminderCondition.rawValue`
    /// (`on`, `off`, `always`); вибрана має рису доступності `isSelected`.
    static func reminderConditionOption(_ condition: String) -> String { "reminderConditionOption_\(condition)" }
    /// «Через»: кнопка одиниці — `"reminderUnitOption_" + ReminderUnit.rawValue` (`minutes`, `hours`, `days`);
    /// вибрана має рису доступності `isSelected`.
    static func reminderUnitOption(_ unit: String) -> String { "reminderUnitOption_\(unit)" }
    /// Поле числа (`UITextField`, числова клавіатура).
    static let reminderAmountField = "reminderAmountField"
    /// «Готово» на панелі над клавіатурою поля «Через».
    static let reminderAmountDoneButton = "reminderAmountDoneButton"
    /// Перемикач «Повторювати» (картка «Повторювати» на головному вікні правила).
    static let reminderRepeatToggle = "reminderRepeatToggle"
    /// Речення-підсумок угорі головного вікна правила (мітка — текст речення, наприклад «Нагадаю через 30 хв,
    /// якщо досі увімкнено, а далі ще 2 рази кожні 10 хв.»; некоректне «Через» / жодного дня — підказка).
    static let reminderSummary = "reminderSummary"
    /// Рядок «Налаштувати повтори» в картці «Повторювати» (лише коли повтор увімкнено): кнопка, що відкриває
    /// екран «Повтори». Мітка (разом зі значенням доступності, якщо воно окремо) містить «Налаштувати повтори»
    /// і поточне значення: «2 рази кожні 10 хв», «кожні 10 хв, поки не перемкну», «Перевірте числа».
    static let reminderRepeatSettingsRow = "reminderRepeatSettingsRow"
    /// Рядок прикладу сповіщення внизу головного вікна: «Сповіщення: <назва> · <текст>».
    static let reminderNotificationPreview = "reminderNotificationPreview"
    /// Рядок під прикладом сповіщення (лише коли дозвіл є): «Затисніть сповіщення, щоб побачити кнопки
    /// «Перемкнути» і «Нагадати через N».»
    static let reminderActionsHint = "reminderActionsHint"
    /// Смужка над реченням-підсумком (лише коли дозвіл відмовлено): «Нагадування збережеться, але не прийде, доки
    /// сповіщення для Switcher вимкнено.»
    static let reminderEditorDisabledNotice = "reminderEditorDisabledNotice"
    /// Кнопка «Відкрити Параметри» у смужці (мітка без шеврона «›»).
    static let reminderEditorSettingsButton = "reminderEditorSettingsButton"
    // Екран «Повтори» (перехід усередині аркуша правила). Панель навігації — системна (рішення 2026-12-06):
    // кнопка «назад» з міткою «Нагадування» і заголовок «Повтори» — у ній; свого ідентифікатора на системну
    // кнопку не покласти, тож тести шукають її за міткою (`XCUIApplication.reminderRepeatBackButton`).
    /// Будь-який елемент-контейнер екрана «Повтори» (наприклад, його прокрутка): є, лише поки екран відкрито.
    static let reminderRepeatScreen = "reminderRepeatScreen"
    /// Речення-підсумок угорі екрана «Повтори» — той самий текст, що `reminderSummary`.
    static let reminderRepeatSummary = "reminderRepeatSummary"
    /// Пояснення внизу екрана «Повтори»: «Повтори прийдуть через 10 і 20 хв після першого нагадування.
    /// Перемикання зупиняє їх.» / «Перемикання зупиняє повтори.».
    static let reminderRepeatExplanation = "reminderRepeatExplanation"
    /// «Видалити нагадування» — лише у вікні наявного правила.
    static let reminderDeleteButton = "reminderDeleteButton"
    /// Тип правила вгорі вікна: кнопка `"reminderKindOption_" + ReminderKind.rawValue` (`afterDuration` —
    /// «Через певний час», `atTime` — «У певний час»); вибрана має рису доступності `isSelected`.
    static func reminderKindOption(_ kind: String) -> String { "reminderKindOption_\(kind)" }
    /// «О» (лише «у певний час»): системне коліщатко годин і хвилин — `DatePicker` у стилі `.wheel`,
    /// 24 год, два барабани (години, хвилини).
    static let reminderTimePicker = "reminderTimePicker"
    /// «Дні» (лише «у певний час»): кружечок дня — `"reminderWeekday_" + mon|tue|wed|thu|fri|sat|sun`
    /// (кнопка; вибраний має рису доступності `isSelected`).
    static func reminderWeekday(_ day: String) -> String { "reminderWeekday_\(day)" }
    /// Примітка про повтори на тиждень наперед — на екрані «Повтори», лише для «у певний час» (на головному
    /// вікні її немає).
    static let reminderRepeatWeekNote = "reminderRepeatWeekNote"
    // Гнучкі повтори: блоки «Скільки разів» і «Кожні» — на екрані «Повтори».
    /// «Скільки разів»: кнопка-варіант `"reminderRepeatCountOption_" + count|untilToggled` (`OptionRow`, як вибір
    /// типу): `count` — кількість у полі числа, `untilToggled` — «Поки не перемкну»; вибрана має рису `isSelected`.
    static func reminderRepeatCountOption(_ option: String) -> String { "reminderRepeatCountOption_\(option)" }
    /// Поле кількості повторів 1…30 (`UITextField`, числова клавіатура, як поле «Через»); є принаймні тоді,
    /// коли вибрано варіант `count`.
    static let reminderRepeatCountField = "reminderRepeatCountField"
    /// «Готово» на панелі над клавіатурою поля кількості.
    static let reminderRepeatCountDoneButton = "reminderRepeatCountDoneButton"
    /// Рядок під «Поки не перемкну» (лише коли цей варіант вибрано).
    static let reminderRepeatUntilToggledNote = "reminderRepeatUntilToggledNote"
    /// «Кожні»: поле інтервалу 1…120 (`UITextField`, числова клавіатура).
    static let reminderRepeatIntervalField = "reminderRepeatIntervalField"
    /// «Готово» на панелі над клавіатурою поля інтервалу.
    static let reminderRepeatIntervalDoneButton = "reminderRepeatIntervalDoneButton"
    /// «Кожні»: кнопка одиниці `"reminderRepeatIntervalUnitOption_" + ReminderRepeatUnit.rawValue` (`minutes` — «хв»,
    /// `hours` — «год»); вибрана має рису `isSelected`.
    static func reminderRepeatIntervalUnitOption(_ unit: String) -> String { "reminderRepeatIntervalUnitOption_\(unit)" }
    /// Лише в тестовому режимі: невидимий елемент, `accessibilityValue` якого — тексти запланованих
    /// у центрі в пам'яті сповіщень у порядку часу спрацювання, через "\n"; порожньо, якщо нічого.
    static let pendingRemindersProbe = "pendingRemindersProbe"
    // Вибір кольору (TonePicker): кнопка кольору `tone` — `"toneOption_" + SwitchTone.rawValue`.
    static func toneOption(_ tone: String) -> String { "toneOption_\(tone)" }
    // Вибір значка (IconPicker, сітка 4×2 на екранах додавання й перемикача): комірка, у якій
    // показано значок `symbol`, — `"iconOption_" + назва символу` (SwitchIcon.rawValue англійською:
    // `checkmark`, `flame`, `custom.kettle`…). Це й сім основних, і восьма комірка, коли в ній показано
    // вибраний значок не з основних. Мітка VoiceOver — українська назва значка («Вогонь», «Чайник»).
    static func iconOption(_ symbol: String) -> String { "iconOption_\(symbol)" }
    // Восьма комірка, поки в ній «…» (відкриває «Усі значки»).
    static let iconOptionMore = "iconOptionMore"
    // Екран «Усі значки»: кнопка значка `symbol` — `"allIconsOption_" + назва символу`.
    static func allIconsOption(_ symbol: String) -> String { "allIconsOption_\(symbol)" }
    /// Кружечок зі значком у картці екрана перемикача (`IconBubble`); мітка VoiceOver — українська назва
    /// значка («Рослина»).
    static let switchScreenIcon = "switchScreenIcon"
}

/// Скільки чекати на появу елемента: з урахуванням анімацій і повільного симулятора.
let uiTimeout: TimeInterval = 10

/// Похибка плаваючої коми в розмірах елементів: на екранах @3x з дробовим зсувом (наприклад, y = 252.67)
/// висота 44 pt приходить як 43.99999999999997. Набагато менша за піксель (1/3 pt), тож вимог не послаблює.
let layoutTolerance: CGFloat = 0.001

extension XCUIApplication {
    /// Запускає застосунок у тестовому режимі: порожнє сховище в пам'яті, онбординг пропущено
    /// (або показано, якщо `showOnboarding`), центр сповіщень у пам'яті. `environment` — додаткові
    /// змінні середовища процесу застосунку (наприклад, `"TZ"` — часовий пояс); `arguments` — додаткові
    /// аргументи запуску (наприклад, `LaunchArgument.notificationsDenied`).
    @MainActor
    static func launchedForTesting(showOnboarding: Bool = false, environment: [String: String] = [:],
                                   arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [LaunchArgument.uiTesting]
        if showOnboarding {
            app.launchArguments.append(LaunchArgument.showOnboarding)
        }
        app.launchArguments += arguments
        app.launchEnvironment.merge(environment) { _, new in new }
        app.launch()
        return app
    }

    /// Кнопка «+» у заголовку списку.
    @MainActor
    var addSwitchButton: XCUIElement {
        buttons[AccessibilityID.addSwitchButton]
    }

    /// Поле «Назва» на екрані додавання — однорядковий `UITextField`.
    @MainActor
    var addSwitchNameField: XCUIElement {
        textFields[AccessibilityID.addSwitchNameField]
    }

    /// Поле редагування назви на екрані перемикача — багаторядковий `UITextView`.
    @MainActor
    var switchNameEditField: XCUIElement {
        textViews[AccessibilityID.switchNameEditField]
    }

    /// Поле «Примітка» на екрані додавання — багаторядкове (`UITextView`).
    @MainActor
    var addSwitchNoteField: XCUIElement {
        textViews[AccessibilityID.addSwitchNoteField]
    }

    /// Поле редагування примітки на екрані перемикача — багаторядкове (`UITextView`).
    @MainActor
    var switchNoteEditField: XCUIElement {
        textViews[AccessibilityID.switchNoteEditField]
    }

    /// Примітка в картці на екрані перемикача (або «Додати примітку»).
    @MainActor
    var switchNoteButton: XCUIElement {
        buttons[AccessibilityID.switchNoteButton]
    }

    /// Кнопка «Готово» над клавіатурою в полі примітки.
    @MainActor
    var noteKeyboardDoneButton: XCUIElement {
        buttons[AccessibilityID.noteKeyboardDoneButton]
    }

    /// Прокрутка екрана перемикача. Шукається в головному вікні: `app.scrollViews.firstMatch`
    /// при відкритій клавіатурі знаходить смугу підказок над нею (теж `ScrollView`, у вікні клавіатури).
    @MainActor
    var switchScreenScrollView: XCUIElement {
        windows.element(boundBy: 0).scrollViews.firstMatch
    }

    /// Прокручує екран перемикача вгору так, як це зробила б людина з відкритою екранною клавіатурою:
    /// пальцем по видимій частині екрана над клавіатурою. `swipeUp()` по всьому `ScrollView` починає
    /// жест там, де його закриває клавіатура, і тоді жест дістається клавіатурі, а не прокрутці.
    /// Жест іде по правому полю екрана (поза картками й кнопками) — щоб це не сприйнялося як натискання.
    @MainActor
    func scrollSwitchScreenUpAboveKeyboard(file: StaticString = #filePath, line: UInt = #line) {
        let scrollView = switchScreenScrollView
        XCTAssertTrue(scrollView.waitForExistence(timeout: uiTimeout), "Немає прокрутки екрана перемикача — відкрито інший екран?", file: file, line: line)
        let scrollFrame = scrollView.frame
        let keyboard = keyboards.firstMatch
        // Верх клавіатури (без смуги підказок і панелі над нею, тож із запасом), або низ прокрутки, якщо клавіатури немає.
        let visibleBottom = keyboard.exists ? min(keyboard.frame.minY, scrollFrame.maxY) : scrollFrame.maxY
        let origin = coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: scrollFrame.maxX - 8, dy: visibleBottom * 0.6))
        let end = origin.withOffset(CGVector(dx: scrollFrame.maxX - 8, dy: visibleBottom * 0.15))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .default, thenHoldForDuration: 0.05)
    }

    /// Рядок списку, у якому є елемент з назвою `name` (назву задає сам тест, тож вона стабільна).
    @MainActor
    func row(named name: String) -> XCUIElement {
        cells.containing(NSPredicate(format: "label == %@", name)).firstMatch
    }

    /// Додає перемикач через екран додавання і чекає, поки його рядок з'явиться в списку.
    @MainActor
    @discardableResult
    func addSwitch(named name: String, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        XCTAssertTrue(addSwitchButton.waitForExistence(timeout: uiTimeout), "Немає кнопки додавання в списку", file: file, line: line)
        addSwitchButton.tapAfterSystemBanner(file: file, line: line)

        let field = addSwitchNameField
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Немає поля назви на екрані додавання", file: file, line: line)
        field.tap()
        field.typeText(name)

        let save = buttons[AccessibilityID.addSwitchSaveButton]
        XCTAssertTrue(save.waitForExistence(timeout: uiTimeout), "Немає кнопки «Додати»", file: file, line: line)
        save.tapAfterSystemBanner(file: file, line: line)

        let row = row(named: name)
        XCTAssertTrue(row.waitForExistence(timeout: uiTimeout), "Рядок «\(name)» не з'явився в списку", file: file, line: line)
        return row
    }

    /// Відкриває екран перемикача з рядка списку.
    @MainActor
    func openSwitch(named name: String, file: StaticString = #filePath, line: UInt = #line) {
        let open = row(named: name).buttons[AccessibilityID.switchRowOpenButton]
        XCTAssertTrue(open.waitForExistence(timeout: uiTimeout), "Немає кнопки відкриття в рядку «\(name)»", file: file, line: line)
        open.tap()
        XCTAssertTrue(
            buttons[AccessibilityID.switchNameButton].waitForExistence(timeout: uiTimeout),
            "Екран перемикача не відкрився", file: file, line: line
        )
    }

    /// Повертається з екрана перемикача до списку.
    @MainActor
    func goBackToList(file: StaticString = #filePath, line: UInt = #line) {
        let back = navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: uiTimeout), "Немає кнопки «Назад»", file: file, line: line)
        back.tapAfterSystemBanner(file: file, line: line)
        XCTAssertTrue(addSwitchButton.waitForExistence(timeout: uiTimeout), "Список не показано", file: file, line: line)
    }

    // MARK: Аркуш правила

    /// Будь-який елемент з ідентифікатором `identifier`.
    @MainActor
    func anyElement(_ identifier: String) -> XCUIElement {
        descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Екран «Повтори» (є, лише поки він відкритий).
    @MainActor
    var reminderRepeatScreen: XCUIElement {
        anyElement(AccessibilityID.reminderRepeatScreen)
    }

    /// Рядок «Налаштувати повтори» на головному вікні правила.
    @MainActor
    var reminderRepeatSettingsRow: XCUIElement {
        buttons[AccessibilityID.reminderRepeatSettingsRow]
    }

    /// Прокручує аркуш правила (головне вікно чи екран «Повтори») до елемента — вгору чи вниз. Жест — по
    /// краю аркуша, поза кнопками, полями й коліщатком, щоб нічого не натиснути й не прокрутити барабанів.
    /// Палець униз (до початку вмісту) — повільно й з паузою в кінці: швидкий жест униз на прокрученому до верху
    /// аркуші — це змах, що закриває аркуш чи (зі змінами) показує панель «Не зберігати» (`ReminderRepeatSwipeUITests`).
    /// Клавіатуру тести ховають перед прокручуванням.
    @MainActor
    func revealInReminderSheet(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let window = windows.element(boundBy: 0)
        // Повільний жест униз прокручує менше (без інерції), тож спроб більше.
        for _ in 0..<12 where !element.isHittable {
            let frame = window.frame
            let x = frame.maxX - 6
            let upper = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: frame.height * 0.35))
            let lower = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: frame.height * 0.7))
            if element.frame.midY < frame.midY {
                // По лівому полю (8 pt, поза полями й кнопками, що починаються з 16 pt): повільний палець з паузою
                // біля правого краю хапає смугу прокрутки й тягне вміст у протилежний бік (як у
                // `revealInAddSwitchSheet`).
                let start = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.minX + 8, dy: frame.height * 0.35))
                let end = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.minX + 8, dy: frame.height * 0.7))
                start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
            } else {
                lower.press(forDuration: 0.05, thenDragTo: upper, withVelocity: .default, thenHoldForDuration: 0.05)
            }
        }
        XCTAssertTrue(element.isHittable, "Елемент «\(element.label)» не видно навіть після прокрутки аркуша правила", file: file, line: line)
    }

    /// Натискає «Налаштувати повтори» на головному вікні правила й чекає на екран «Повтори».
    @MainActor
    func openReminderRepeatSettings(file: StaticString = #filePath, line: UInt = #line) {
        let row = reminderRepeatSettingsRow
        XCTAssertTrue(row.waitForExistence(timeout: uiTimeout), "Немає рядка «Налаштувати повтори» — «Повторювати» вимкнено?", file: file, line: line)
        revealInReminderSheet(row, file: file, line: line)
        row.tap()
        XCTAssertTrue(reminderRepeatScreen.waitForExistence(timeout: uiTimeout), "Натискання на «Налаштувати повтори» не відкрило екран «Повтори»", file: file, line: line)
    }

    /// Системний жест «назад»: палець ставиться біля самого лівого краю екрана (≈4 pt від краю, посередині
    /// висоти) і тягнеться вправо до 80 % ширини. Справність жесту перевіряє
    /// `SwitchHistoryUITests.testSwipeFromLeftEdgeReturnsToList` (екран перемикача → список).
    @MainActor
    func swipeBackFromLeftEdge() {
        let window = windows.element(boundBy: 0)
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .default, thenHoldForDuration: 0.05)
    }

    /// Мітка системної кнопки «назад» на екрані «Повтори» (на iOS 26 на екрані лише стрілка, «Нагадування» — мітка для VoiceOver).
    static let reminderRepeatBackTitle = "Нагадування"
    /// Заголовок екрана «Повтори» на системній панелі навігації.
    static let reminderRepeatTitle = "Повтори"

    /// Системна кнопка «назад» на панелі навігації екрана «Повтори» — «‹ Нагадування». Шукається лише на панелях
    /// навігації: своя кнопка з тим самим підписом у вмісті екрана сюди не потрапляє. Панель екрана перемикача
    /// під аркушем теж є в дереві доступності, але її кнопка «назад» — «Перемикачі».
    @MainActor
    var reminderRepeatBackButton: XCUIElement {
        navigationBars.buttons.matching(NSPredicate(format: "label == %@", Self.reminderRepeatBackTitle)).firstMatch
    }

    /// Системна панель навігації екрана «Повтори» — та, на якій кнопка «назад» «Нагадування».
    @MainActor
    var reminderRepeatNavigationBar: XCUIElement {
        navigationBars.containing(NSPredicate(format: "elementType == %d AND label == %@",
                                              XCUIElement.ElementType.button.rawValue, Self.reminderRepeatBackTitle))
            .firstMatch
    }

    /// Екран «Повтори» показує системну панель навігації: на ній кнопка «назад» «Нагадування» (її можна натиснути)
    /// і заголовок «Повтори». Свого заголовка «Повтори» й своєї кнопки «Нагадування» у вмісті екрана немає —
    /// усі такі елементи на екрані лежать на панелі.
    @MainActor
    func expectReminderRepeatSystemNavigationBar(file: StaticString = #filePath, line: UInt = #line) {
        let bar = reminderRepeatNavigationBar
        XCTAssertTrue(bar.waitForExistence(timeout: uiTimeout),
                      "На екрані «Повтори» немає системної панелі навігації з кнопкою «‹ Нагадування» (панелі: \(navigationBarsDescription))",
                      file: file, line: line)
        let back = reminderRepeatBackButton
        XCTAssertTrue(waitUntil { back.exists && back.isHittable },
                      "Системну кнопку «‹ Нагадування» не можна натиснути", file: file, line: line)
        let title = NSPredicate(format: "label == %@", Self.reminderRepeatTitle)
        let barTitles = bar.staticTexts.matching(title)
        XCTAssertTrue(barTitles.firstMatch.waitForExistence(timeout: uiTimeout),
                      "На панелі навігації екрана «Повтори» немає заголовка «Повтори» (панелі: \(navigationBarsDescription))",
                      file: file, line: line)
        XCTAssertEqual(staticTexts.matching(title).count, barTitles.count,
                       "На екрані «Повтори» є свій заголовок «Повтори» поза панеллю навігації", file: file, line: line)
        let backLabel = NSPredicate(format: "label == %@", Self.reminderRepeatBackTitle)
        XCTAssertEqual(buttons.matching(backLabel).count, navigationBars.buttons.matching(backLabel).count,
                       "На екрані «Повтори» є своя кнопка «Нагадування» поза панеллю навігації", file: file, line: line)
    }

    /// Головне вікно правила — без системної панелі навігації: лише своя шапка «Скасувати» / «Зберегти»
    /// (обидві можна натиснути, і вони не на панелі навігації). Панель екрана перемикача під аркушем є в дереві
    /// доступності, але закрита аркушем, тож її натиснути не можна; тому перевіряється, що жодної панелі
    /// навігації натиснути не можна. Чекає, поки панель «Повторів» сховається після повернення.
    @MainActor
    func expectReminderEditorOwnHeaderOnly(file: StaticString = #filePath, line: UInt = #line) {
        let cancel = buttons[AccessibilityID.reminderEditorCancelButton]
        let save = buttons[AccessibilityID.reminderEditorSaveButton]
        XCTAssertTrue(save.waitForExistence(timeout: uiTimeout), "Немає «Зберегти» — головне вікно правила не показано", file: file, line: line)
        let noBar = waitUntil { self.navigationBars.allElementsBoundByIndex.allSatisfy { !$0.isHittable } }
        XCTAssertTrue(noBar, "На головному вікні правила видно системну панель навігації (панелі: \(navigationBarsDescription))",
                      file: file, line: line)
        revealInReminderSheet(save, file: file, line: line)
        XCTAssertTrue(cancel.isHittable, "На головному вікні правила «Скасувати» не можна натиснути", file: file, line: line)
        XCTAssertTrue(save.isHittable, "На головному вікні правила «Зберегти» не можна натиснути", file: file, line: line)
        XCTAssertFalse(navigationBars.buttons[AccessibilityID.reminderEditorCancelButton].exists,
                       "«Скасувати» — на системній панелі навігації, а не у своїй шапці", file: file, line: line)
        XCTAssertFalse(navigationBars.buttons[AccessibilityID.reminderEditorSaveButton].exists,
                       "«Зберегти» — на системній панелі навігації, а не у своїй шапці", file: file, line: line)
    }

    /// Панелі навігації в дереві доступності (для повідомлень про помилку): кнопки й написи на кожній.
    @MainActor
    var navigationBarsDescription: String {
        let bars = navigationBars.allElementsBoundByIndex.map { bar in
            let items = bar.buttons.allElementsBoundByIndex.map { "кнопка «\($0.label)»" }
                + bar.staticTexts.allElementsBoundByIndex.map { "напис «\($0.label)»" }
            return "[\(items.joined(separator: ", ")); натиснути \(bar.isHittable ? "можна" : "не можна")]"
        }
        return bars.isEmpty ? "немає" : bars.joined(separator: " ")
    }

    /// Повертається з екрана «Повтори» системною кнопкою «‹ Нагадування» на панелі навігації й чекає на головне
    /// вікно правила.
    @MainActor
    func closeReminderRepeatSettings(file: StaticString = #filePath, line: UInt = #line) {
        let back = reminderRepeatBackButton
        XCTAssertTrue(back.waitForExistence(timeout: uiTimeout),
                      "На екрані «Повтори» немає системної кнопки «‹ Нагадування» на панелі навігації (панелі: \(navigationBarsDescription))",
                      file: file, line: line)
        XCTAssertTrue(waitUntil { back.isHittable }, "Системну кнопку «‹ Нагадування» не можна натиснути", file: file, line: line)
        back.tap()
        XCTAssertTrue(reminderRepeatScreen.waitForNonExistence(timeout: uiTimeout), "Екран «Повтори» не закрився після «‹ Нагадування»", file: file, line: line)
        XCTAssertTrue(
            buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
            "Після «‹ Нагадування» не видно головного вікна правила (немає «Зберегти»)", file: file, line: line
        )
    }
}

/// Чекає, поки умова стане істинною (перевіряє кожні пів секунди). Те саме, що `XCTestCase.waitForCondition`,
/// для помічників поза тестовим класом.
@MainActor
func waitUntil(timeout: TimeInterval = uiTimeout, _ condition: () -> Bool) -> Bool {
    let deadline = Date.now.addingTimeInterval(timeout)
    repeat {
        if condition() { return true }
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "пауза")], timeout: 0.5)
    } while Date.now < deadline
    return condition()
}

/// Текст зі звичайними пробілами замість нерозривних (U+00A0): видимі тексти можуть мати нерозривні пробіли.
func plainText(_ text: String) -> String {
    text.replacingOccurrences(of: "\u{00A0}", with: " ")
}

extension XCUIElement {
    /// Мітка і значення доступності разом (зі звичайними пробілами): рядок-кнопка може віддати значення
    /// і в мітці, і окремо в `value`.
    @MainActor
    var plainLabelAndValue: String {
        guard exists else { return "" }
        let value = (self.value as? String) ?? ""
        return plainText(value.isEmpty ? label : "\(label) \(value)")
    }
}

/// Скільки чекати, поки системний банер сповіщення сховається сам (на iPhone — близько 5 с).
let systemBannerTimeout: TimeInterval = 15

extension XCUIElement {
    /// Натискає, дочекавшись, поки зникне системний банер сповіщення. На справжньому iPhone банер
    /// (повідомлення з інших застосунків) з'являється згори й перекриває «+», «Назад», «Додати»:
    /// натискання дістається банеру, а не кнопці. У симуляторі банерів зазвичай немає — тоді просто натискає.
    @MainActor
    func tapAfterSystemBanner(file: StaticString = #filePath, line: UInt = #line) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let banner = springboard.descendants(matching: .any).matching(identifier: "NotificationShortLookView").firstMatch
        if banner.exists, !banner.waitForNonExistence(timeout: systemBannerTimeout) {
            XCTFail(
                "Системний банер сповіщення не зник за \(Int(systemBannerTimeout)) с і перекриває верх екрана — на iPhone увімкніть «Не турбувати»",
                file: file, line: line
            )
            return
        }
        tap()
    }

    /// Свайп ліворуч, який відкриває дії рядка й не доходить до «повного свайпу»: `swipeLeft()` буває
    /// надто довгим, і тоді список одразу виконує першу дію, не показавши кнопку.
    @MainActor
    func revealTrailingSwipeActions() {
        let start = coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5))
        let end = coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
    }

    /// Стирає текст у полі, яке вже має фокус клавіатури (курсор у кінці).
    @MainActor
    func clearText() {
        let current = (value as? String) ?? ""
        guard !current.isEmpty else { return }
        typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
    }
}

extension XCTestCase {
    /// Чекає, поки рамка елемента перестане рухатися (аркуш догорнувся, перехід, прокрутка чи анімація скінчилися).
    @MainActor
    func settle(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: uiTimeout), "Немає елемента «\(element.identifier)»", file: file, line: line)
        var previous = CGRect.null
        let settled = waitForCondition {
            let frame = element.frame
            defer { previous = frame }
            return frame == previous
        }
        XCTAssertTrue(settled, "Екран не зупинився", file: file, line: line)
    }

    /// Прокручує екран, доки елемент не стане видно повністю — між `top` (низ шапки чи панелі навігації) і низом
    /// вікна без 40 pt смужки «додому» (вона лягає на вміст). Жест — по правому полю екрана (8 pt від краю), поза картками, кнопками й рядками списку, і в межах
    /// прокручуваної частини: від `top` до низу вікна без 40 pt смужки «додому» (нерухома шапка над списком на
    /// найбільшому шрифті займає пів екрана, і жест по ній нічого не прокручує).
    @MainActor
    func reveal(_ element: XCUIElement, below top: CGFloat, in app: XCUIApplication,
                file: StaticString = #filePath, line: UInt = #line) {
        let window = app.windows.element(boundBy: 0)
        let screen = window.frame
        let x = screen.maxX - 8
        let areaHeight = max(screen.maxY - 40 - top, 40)
        let upper = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: top + areaHeight * 0.25))
        let lower = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: top + areaHeight * 0.75))
        let bottom = screen.maxY - 40
        settle(element, file: file, line: line)
        for _ in 0..<16 {
            let frame = element.frame
            if frame.minY >= top, frame.maxY <= bottom { break }
            if frame.maxY > bottom {
                lower.press(forDuration: 0.05, thenDragTo: upper, withVelocity: .default, thenHoldForDuration: 0.05)
            } else {
                upper.press(forDuration: 0.05, thenDragTo: lower, withVelocity: .default, thenHoldForDuration: 0.05)
            }
            settle(element, file: file, line: line)
        }
        XCTAssertTrue(element.frame.minY >= top && element.frame.maxY <= bottom,
                      "Не вдалося показати повністю «\(element.label)»: \(element.frame), видно від \(top) до \(bottom)",
                      file: file, line: line)
    }

    /// Екран додавання: назва → «Готово» на клавіатурі → колір `tone` (`SwitchTone.rawValue`) → «Додати» → рядок
    /// у списку. Колір вибирається явно, щоб тест не залежав від кольору за замовчуванням.
    @MainActor
    func addSwitch(named name: String, tone: String, in app: XCUIApplication,
                   file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.addSwitchButton.waitForExistence(timeout: uiTimeout), "Немає кнопки додавання в списку", file: file, line: line)
        app.addSwitchButton.tapAfterSystemBanner(file: file, line: line)
        let field = app.addSwitchNameField
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Немає поля назви на екрані додавання", file: file, line: line)
        XCTAssertTrue(waitUntilHittable(app.buttons[AccessibilityID.addSwitchSaveButton]), "Екран додавання не показано повністю", file: file, line: line)
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: uiTimeout), "Клавіатура не відкрилася", file: file, line: line)
        field.typeText(name)
        field.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: uiTimeout), "Клавіатура не сховалася", file: file, line: line)

        let option = app.buttons[AccessibilityID.toneOption(tone)]
        XCTAssertTrue(waitUntilHittable(option), "Не видно кольору \(tone)", file: file, line: line)
        option.tap()
        XCTAssertTrue(waitForSelected(option), "Натискання не обрало колір \(tone)", file: file, line: line)

        app.buttons[AccessibilityID.addSwitchSaveButton].tap()
        XCTAssertTrue(app.row(named: name).waitForExistence(timeout: uiTimeout), "Рядок «\(name)» не з'явився в списку", file: file, line: line)
    }

    /// Чекає, поки елемент стане доступним для натискання (наприклад, сторінка онбордингу догорнулася).
    @MainActor
    func waitUntilHittable(_ element: XCUIElement, timeout: TimeInterval = uiTimeout) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND hittable == true"), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// Чекає, поки значення елемента (`value`) стане `expected`.
    @MainActor
    func waitForValue(_ expected: String, of element: XCUIElement, timeout: TimeInterval = uiTimeout) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", expected), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// Чекає, поки текстове поле стане порожнім. Порожній `UITextView` у симуляторі повертає
    /// `value` == `""`, а на справжньому iPhone — `nil`; обидва означають «порожньо».
    @MainActor
    func waitForEmptyValue(of element: XCUIElement, timeout: TimeInterval = uiTimeout) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == nil OR value == ''"), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// Перевіряє, що умова `format` для елемента НЕ стала істинною за `duration` секунд
    /// (наприклад, клавіатура не з'явилася, екран не закрився). Повертає `true`, якщо так і було.
    @MainActor
    func stays(_ element: XCUIElement, withoutBecoming format: String, for duration: TimeInterval) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: format), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: duration) == .timedOut
    }

    /// Чекає, поки елемент стане обраним (риса доступності `isSelected`).
    @MainActor
    func waitForSelected(_ element: XCUIElement, timeout: TimeInterval = uiTimeout) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "selected == true"), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// Чекає, поки мітка елемента (`label`) стане `expected`.
    @MainActor
    func waitForLabel(_ expected: String, of element: XCUIElement, timeout: TimeInterval = uiTimeout) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", expected), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// Чекає, поки умова стане істинною (перевіряє кожні пів секунди).
    @MainActor
    func waitForCondition(timeout: TimeInterval = uiTimeout, _ condition: () -> Bool) -> Bool {
        waitUntil(timeout: timeout, condition)
    }

    /// Чекає, поки мітка елемента — без різниці між звичайними й нерозривними пробілами — стане `expected`.
    @MainActor
    func waitForPlainLabel(_ expected: String, of element: XCUIElement, timeout: TimeInterval = uiTimeout) -> Bool {
        waitForCondition(timeout: timeout) { element.exists && plainText(element.label) == expected }
    }

    /// Чекає, поки рядок «Налаштувати повтори» покаже рівно значення `value`: мітка — «Налаштувати повтори»,
    /// значення доступності — `value` (без різниці між звичайними й нерозривними пробілами). Точне порівняння:
    /// «5 разів кожні 10 хв» не збігається з «15 разів кожні 10 хв».
    @MainActor
    func waitForRepeatSettingsValue(_ value: String, in app: XCUIApplication, timeout: TimeInterval = uiTimeout) -> Bool {
        let row = app.reminderRepeatSettingsRow
        return waitForCondition(timeout: timeout) {
            row.exists && plainText(row.label) == "Налаштувати повтори"
                && plainText((row.value as? String) ?? "") == value
        }
    }

    /// Чекає, поки рядок прикладу сповіщення стане рівно «Сповіщення: <назва> · <текст>» — заголовок як
    /// у справжньому сповіщенні (лише назва перемикача `switchName`, без значка — рішення 2026-12-09) і текст `body`.
    @MainActor
    func waitForNotificationPreview(switchName: String, body: String,
                                    in app: XCUIApplication, timeout: TimeInterval = uiTimeout) -> Bool {
        let preview = app.anyElement(AccessibilityID.reminderNotificationPreview)
        let expected = "Сповіщення: \(switchName) · \(body)"
        return waitForCondition(timeout: timeout) {
            preview.exists && plainText(preview.label) == expected
        }
    }

    /// Мітка рядка прикладу сповіщення (для повідомлень про помилку).
    @MainActor
    func notificationPreviewLabel(in app: XCUIApplication) -> String {
        let preview = app.anyElement(AccessibilityID.reminderNotificationPreview)
        return preview.exists ? preview.label : "немає рядка"
    }
}

// MARK: - Вікно правила: спільні кроки й перевірки

/// Тексти своєї панелі «Не зберігати» (погоджено 2026-12-14).
enum DiscardPanelText {
    /// Вікно правила, нове правило (`.new`): і на екрані перемикача, і нова чернетка поверх «Новий перемикач».
    static let newRule = "Нове нагадування не збережеться."
    /// Вікно правила, наявне правило (`.existing`): і збережене, і вже додана чернетка в «Новий перемикач».
    static let editedRule = "Зміни в нагадуванні не збережуться."
    /// «Новий перемикач» з назвою чи приміткою, без чернеток нагадувань.
    static let switchOnly = "Перемикач не збережеться."
}

extension XCUIApplication {
    /// Запускає застосунок у тестовому режимі (`arguments` — додаткові аргументи запуску), додає перемикач `name` і
    /// відкриває його екран.
    @MainActor
    static func launchedOnSwitchScreen(named name: String, arguments: [String] = [],
                                       file: StaticString = #filePath, line: UInt = #line) -> XCUIApplication {
        let app = XCUIApplication.launchedForTesting(arguments: arguments)
        app.addSwitch(named: name, file: file, line: line)
        app.openSwitch(named: name, file: file, line: line)
        return app
    }

    /// «Скасувати» вгорі вікна правила (спершу прокручує до неї, якщо вікно гортали).
    @MainActor
    func tapReminderEditorCancel(file: StaticString = #filePath, line: UInt = #line) {
        let cancel = buttons[AccessibilityID.reminderEditorCancelButton]
        XCTAssertTrue(cancel.waitForExistence(timeout: uiTimeout), "Немає «Скасувати» у вікні правила", file: file, line: line)
        revealInReminderSheet(cancel, file: file, line: line)
        cancel.tap()
    }

    /// Кнопки своєї панелі «Скасувати» (`ids`) не закриті клавіатурою: клавіатури немає або обидві кнопки цілком вище
    /// за її верх.
    @MainActor
    func discardPanelButtonsClearOfKeyboard(_ ids: DiscardPanelIDs) -> Bool {
        let keyboard = keyboards.firstMatch
        guard keyboard.exists else { return true }
        let top = keyboard.frame.minY
        return keepEditingButton(ids).frame.maxY <= top + layoutTolerance && discardButton(ids).frame.maxY <= top + layoutTolerance
    }
}

extension XCTestCase {
    /// Мітка елемента зі звичайними пробілами (для повідомлень про помилку); «немає елемента», якщо його немає.
    @MainActor
    func elementLabel(_ element: XCUIElement) -> String {
        element.exists ? plainText(element.label) : "немає елемента"
    }

    /// Вікно правила відкрите й не зсунуте: «Скасувати» і «Зберегти» можна натиснути.
    @MainActor
    func expectReminderEditorOpen(in app: XCUIApplication, after action: String,
                                  file: StaticString = #filePath, line: UInt = #line) {
        let save = app.buttons[AccessibilityID.reminderEditorSaveButton]
        XCTAssertTrue(save.exists, "\(action) закрило вікно правила", file: file, line: line)
        app.revealInReminderSheet(save, file: file, line: line)
        XCTAssertTrue(waitUntilHittable(save), "Після \(action) «Зберегти» не можна натиснути", file: file, line: line)
        XCTAssertTrue(waitUntilHittable(app.buttons[AccessibilityID.reminderEditorCancelButton]),
                      "Після \(action) «Скасувати» не можна натиснути", file: file, line: line)
    }

    /// Вікно правила закрилося, видно екран перемикача.
    @MainActor
    func expectReminderEditorClosedToSwitchScreen(in app: XCUIApplication, after action: String,
                                                  file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.buttons[AccessibilityID.reminderEditorSaveButton].waitForNonExistence(timeout: uiTimeout),
                      "\(action) не закрило вікно правила", file: file, line: line)
        XCTAssertTrue(waitUntilHittable(app.buttons[AccessibilityID.switchNameButton]),
                      "Після \(action) не видно екрана перемикача", file: file, line: line)
    }

    /// Чекає, поки екранна клавіатура знову на екрані, а поле `field` — у фокусі клавіатури (атрибут XCUITest
    /// `hasKeyboardFocus`).
    @MainActor
    func waitForKeyboardBack(focusedOn field: XCUIElement, in app: XCUIApplication, timeout: TimeInterval = uiTimeout) -> Bool {
        waitForCondition(timeout: timeout) {
            app.keyboards.firstMatch.exists && ((field.value(forKey: "hasKeyboardFocus") as? Bool) ?? false)
        }
    }

    /// Чекає, поки екранна клавіатура виїхала на екран і зупинилася, а `element` (кнопка, яку тест натисне далі) перестав
    /// рухатися: рамки клавіатури й елемента однакові `checks` перевірок поспіль (кожні 0,2 с). Клавіатура буває ще не
    /// виїхала, коли текст уже набрано (видно лише панель «Готово»); виїжджаючи, вона прокручує вміст аркуша, і
    /// натискання в цю мить потрапляє на рухомий вміст, а не на кнопку (BACKLOG «Нестабільні екранні тести»,
    /// `ReminderEditorDiscardPanelUITests.testCancelWithKeyboardOpenShowsPanelButtonsAboveKeyboard`).
    @MainActor
    func waitForKeyboardSettled(before element: XCUIElement, in app: XCUIApplication, checks: Int = 3,
                                timeout: TimeInterval = uiTimeout) -> Bool {
        let keyboard = app.keyboards.firstMatch
        let screenBottom = app.windows.element(boundBy: 0).frame.maxY
        let deadline = Date.now.addingTimeInterval(timeout)
        var previous: [CGRect] = []
        var stable = 0
        while Date.now < deadline {
            let shown = keyboard.exists && keyboard.frame.minY < screenBottom - 1
            let frames = [shown ? keyboard.frame : .null, element.exists ? element.frame : .null]
            if shown, element.exists, frames == previous {
                stable += 1
                if stable >= checks { return true }
            } else {
                stable = 0
            }
            previous = frames
            _ = XCTWaiter().wait(for: [XCTestExpectation(description: "пауза")], timeout: 0.2)
        }
        return false
    }

    /// «Натискання» сповіщення в тестовому режимі (`LaunchArgument.notificationTapOnActivate`): застосунок іде у фон і
    /// повертається — так, ніби натиснули сповіщення перемикача з аргументу запуску.
    @MainActor
    func simulateNotificationTap(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(waitForCondition { app.state != .runningForeground }, "Застосунок не пішов у фон", file: file, line: line)
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: uiTimeout), "Застосунок не повернувся з фону", file: file, line: line)
    }
}

// MARK: - Закріплена шапка аркуша

/// Рамки кнопок шапки аркуша («Скасувати» і «Зберегти» / «Додати»).
struct SheetHeaderFrames {
    let cancel: CGRect
    let confirm: CGRect
}

extension XCUIApplication {
    /// Низ системного рядка стану (верх безпечної зони) — з рядка стану springboard; застосунок свого рядка стану в
    /// дереві доступності не має. 0, якщо рядка стану немає.
    @MainActor
    var safeAreaTop: CGFloat {
        let statusBar = XCUIApplication(bundleIdentifier: "com.apple.springboard").statusBars.firstMatch
        return statusBar.exists ? statusBar.frame.maxY : 0
    }

    /// Рамки кнопок шапки (ідентифікатори `cancelID` і `confirmID`), коли вони перестали рухатися.
    @MainActor
    func sheetHeaderFrames(cancelID: String, confirmID: String) -> SheetHeaderFrames {
        let cancel = buttons[cancelID]
        let confirm = buttons[confirmID]
        var previous: [CGRect] = []
        _ = waitUntil {
            let frames = [cancel.frame, confirm.frame]
            defer { previous = frames }
            return cancel.exists && confirm.exists && frames == previous
        }
        return SheetHeaderFrames(cancel: cancel.frame, confirm: confirm.frame)
    }
}

extension XCTestCase {
    /// Шапка аркуша закріплена (рішення 2026-12-15): «Скасувати» і «Зберегти» / «Додати» стоять там само, де одразу
    /// після відкриття вікна (`resting`), хоч би що прокручувалося під ними, повністю нижче за рядок стану (верх
    /// безпечної зони), вище за клавіатуру, якщо вона відкрита, і їх можна натиснути. `what` — що зроблено перед
    /// перевіркою (для повідомлень).
    @MainActor
    func expectSheetHeaderPinned(_ resting: SheetHeaderFrames, cancelID: String, confirmID: String, what: String,
                                 in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let now = app.sheetHeaderFrames(cancelID: cancelID, confirmID: confirmID)
        let top = app.safeAreaTop
        let keyboard = app.keyboards.firstMatch
        let bottom = keyboard.exists ? keyboard.frame.minY : app.windows.element(boundBy: 0).frame.maxY
        for (name, frame, rest, id) in [("«Скасувати»", now.cancel, resting.cancel, cancelID),
                                        ("кнопку підтвердження", now.confirm, resting.confirm, confirmID)] {
            XCTAssertEqual(frame.minY, rest.minY, accuracy: 1,
                           "\(what): шапка поїхала — \(name) на y \(frame.minY), а одразу після відкриття була на \(rest.minY)",
                           file: file, line: line)
            XCTAssertGreaterThanOrEqual(frame.minY, top - layoutTolerance,
                                        "\(what): \(name) (\(frame)) заходить за верхній край — вище за рядок стану (до \(top))",
                                        file: file, line: line)
            XCTAssertLessThanOrEqual(frame.maxY, bottom + layoutTolerance,
                                     "\(what): \(name) (\(frame)) нижче за клавіатуру чи край екрана (\(bottom))", file: file, line: line)
            XCTAssertTrue(app.buttons[id].isHittable, "\(what): \(name) не можна натиснути", file: file, line: line)
        }
    }
}
