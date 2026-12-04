# Switcher

iOS-застосунок для перемикачів-нагадувань. Користувач вмикає перемикач («Полила квіти», «Газ горить», «Двері зачинені»), а застосунок записує дату й час і зберігає історію. До перемикача можна додати нагадування: наприклад, «газ горить уже 30 хв» або «о 22:00 двері досі не зачинені».

Що вміє застосунок — у [FEATURES.md](FEATURES.md). Плани й погоджені рішення — у [BACKLOG.md](BACKLOG.md).

## Вимоги

- Xcode 26 або новіший (Swift 6, SwiftUI, SwiftData, Swift Testing)
- iOS 18.0+, лише iPhone
- Без сторонніх залежностей і без сервера: усі дані лежать на телефоні

## Збірка й запуск

Відкрити `Switcher.xcodeproj` у Xcode, вибрати схему `Switcher` і симулятор, натиснути Run.

З терміналу:

```sh
xcodebuild build -project Switcher.xcodeproj -scheme Switcher \
  -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO
```

### На свій iPhone (безкоштовний Apple ID)

1. Xcode → Settings → Accounts → «+» → Apple ID.
2. Під'єднати iPhone. На ньому має бути ввімкнено Параметри → Конфіденційність і безпека → Режим розробника.
3. Зібрати на пристрій і встановити:

   ```sh
   xcodebuild build -project Switcher.xcodeproj -scheme Switcher \
     -destination 'id=<UDID>' -allowProvisioningUpdates DEVELOPMENT_TEAM=<TEAM_ID> \
     -derivedDataPath build/device
   xcrun devicectl device install app --device <UDID> \
     build/device/Build/Products/Debug-iphoneos/Switcher.app
   ```

   UDID показує `xcrun devicectl list devices`.
4. Перший раз на iPhone: Параметри → Загальні → VPN і керування пристроями → «Довіряти» розробнику.

Збірка з безкоштовним акаунтом працює 7 днів, потім її треба встановити знову. Дані при цьому зберігаються.

## Тести

- `SwitcherTests/` — модульні тести на Swift Testing. Швидкі, їх проганяють після кожної зміни.
- `SwitcherUITests/` — екранні тести на XCTest. Вони запускають застосунок і натискають на екран. Ідуть на симуляторі «iPhone 17e» з екранною клавіатурою.

Команди, особливості симулятора й пісочниці описано в [CLAUDE.md](CLAUDE.md).

## Структура

```
Switcher/
  Models/          модель SwiftData, планувальник нагадувань, форматування текстів
  Notifications/   локальні сповіщення: дозвіл, планування, кнопка «Перемкнути»
  Reminders/       розділ «Нагадування» і вікно правила
  Components/      спільні елементи інтерфейсу
  Onboarding/      вітальні сторінки при першому запуску
SwitcherTests/     модульні тести
SwitcherUITests/   екранні тести
scripts/           службові скрипти
.claude/agents/    субагенти для розробки з Claude Code
```

## Як ведеться розробка

Проєкт розробляється з Claude Code. Кожна задача проходить ланцюжок субагентів:

1. `test-author` пише тести, які поки падають.
2. `implementer` пише код, щоб вони пройшли.
3. `reviewer` перевіряє результат.

Перед злиттям гілки `tester` дивиться на застосунок у симуляторі. Подробиці — у [CLAUDE.md](CLAUDE.md).
