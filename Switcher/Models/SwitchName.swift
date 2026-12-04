import Foundation

/// Рішення делегата поля «Назва» чи «Примітка» про правку від UIKit — до того, як вона потрапить у поле.
nonisolated enum SwitchNameEdit: Equatable, Sendable {
    case accept
    /// Делегат сам ставить текст; `cursor` — зсув UTF-16.
    case replace(text: String, cursor: Int)
    case reject
    /// «Готово» в полі назви: текст не змінюється, редагування завершується.
    case finish
}

/// Довжина рахується в символах, які бачить людина (`Character`), а не в скалярах Unicode.
nonisolated enum SwitchName {
    static let maxLength = 30

    static func limited(_ text: String) -> String {
        text.count > maxLength ? String(text.prefix(maxLength)) : text
    }

    static func forSaving(_ text: String) -> String {
        forSaving(text, maxLength: maxLength)
    }

    fileprivate static func forSaving(_ text: String, maxLength: Int) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Якщо межа припала на пробіл між словами, він не лишається в кінці.
        return String(trimmed.prefix(maxLength)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func counterText(for text: String) -> String {
        "\(text.count) / \(maxLength)"
    }

    /// Буває лише зі старою назвою, створеною до появи межі: «Готово» збереже лише перші `maxLength` символів.
    static func isOverLimit(_ text: String) -> Bool {
        text.count > maxLength
    }

    static func counterAccessibilityLabel(for text: String) -> String {
        let label = "Символів: \(text.count) з \(maxLength)"
        return isOverLimit(text) ? "\(label). Після змін буде збережено лише перші \(maxLength)" : label
    }
}

/// Переноси рядка всередині примітки — її частина (кожен — один символ), по краях обрізаються.
/// Порожня примітка — примітки немає.
nonisolated enum SwitchNote {
    static let maxLength = 200

    static func forSaving(_ text: String) -> String {
        SwitchName.forSaving(text, maxLength: maxLength)
    }

    static func counterText(for text: String) -> String {
        "\(text.count) / \(maxLength)"
    }

    static func counterAccessibilityLabel(for text: String) -> String {
        "Символів: \(text.count) з \(maxLength)"
    }

    /// Як у назві, але Return вставляє перенос рядка, а «Готово» не буває.
    static func edit(_ text: String, range: NSRange, replacement: String) -> SwitchNameEdit {
        SwitchName.edit(
            text, range: range, replacement: replacement,
            maxLength: maxLength, keepsNewlines: true, allowsNewlineFinish: false, keepsWordsWhole: true
        )
    }

    static func edit(from old: String, to new: String) -> SwitchNameEdit {
        SwitchName.edit(from: old, to: new, maxLength: maxLength, keepsNewlines: true)
    }
}

// MARK: - Правка в полі «Назва» чи «Примітка» до того, як вона потрапить у поле

nonisolated extension SwitchName {
    /// Результат не довший за `max(maxLength, text.count)`: правка, що не збільшує текст, приймається завжди
    /// (навіть у старій назві понад межу), а з вставки лишається те, що влазить. Виправлення чи підказка
    /// одного слова — уся або `.reject` (можна лише відкинути кінцевий пробіл). Переноси у вставці стають
    /// пробілами; якщо `allowsNewlineFinish`, заміна з самих переносів — це «Готово».
    static func edit(_ text: String, range: NSRange, replacement: String, allowsNewlineFinish: Bool) -> SwitchNameEdit {
        edit(
            text, range: range, replacement: replacement,
            maxLength: maxLength, keepsNewlines: false, allowsNewlineFinish: allowsNewlineFinish, keepsWordsWhole: true
        )
    }

    /// `keepsWordsWhole: false` — без винятку для одного слова: вставка завжди обрізається.
    fileprivate static func edit(
        _ text: String, range: NSRange, replacement: String,
        maxLength: Int, keepsNewlines: Bool, allowsNewlineFinish: Bool, keepsWordsWhole: Bool
    ) -> SwitchNameEdit {
        let source = text as NSString
        let length = source.length
        guard range.location >= 0, range.length >= 0,
              range.location <= length, range.length <= length - range.location
        else { return .reject }

        if allowsNewlineFinish, !replacement.isEmpty, replacement.allSatisfy(\.isNewline) {
            return .finish
        }

        // Межі діапазону — по межах символів: курсор усередині символу стає після нього,
        // виділення розширюється до цілих символів.
        var target = range
        var isSnapped = false
        if target.location < length {
            let character = source.rangeOfComposedCharacterSequence(at: target.location)
            if character.location != target.location {
                if target.length == 0 {
                    target.location = NSMaxRange(character)
                } else {
                    target.length += target.location - character.location
                    target.location = character.location
                }
                isSnapped = true
            }
        }
        if target.length > 0, NSMaxRange(target) < length {
            let character = source.rangeOfComposedCharacterSequence(at: NSMaxRange(target))
            if character.location != NSMaxRange(target) {
                target.length = NSMaxRange(character) - target.location
                isSnapped = true
            }
        }

        let joinsNewlines = !keepsNewlines && replacement.contains(where: \.isNewline)
        let insertion = joinsNewlines ? joiningNewlines(replacement) : replacement
        let prefix = source.substring(to: target.location)
        let suffix = source.substring(from: NSMaxRange(target))
        let limit = max(maxLength, text.count)

        // Виправлення чи підказка одного слова («квти» → «квіти», «кух» → «Кухні », наступне слово
        // «кухні ») — усе або нічого: обрізане слово гірше за незмінене.
        if keepsWordsWhole, isWordEdit(replacing: source.substring(with: target), with: insertion) {
            if (prefix + insertion + suffix).count <= limit {
                if !isSnapped, !joinsNewlines { return .accept }
                return .replace(text: prefix + insertion + suffix, cursor: target.location + (insertion as NSString).length)
            }
            // Кінцевий пробіл можна відкинути, якщо без нього слово влазить.
            if insertion.last == " " {
                let word = String(insertion.dropLast())
                if (prefix + word + suffix).count <= limit {
                    return .replace(text: prefix + word + suffix, cursor: target.location + (word as NSString).length)
                }
            }
            return .reject
        }

        // Скільки перших символів вставки влазить. Символи на стиках можуть зливатися
        // (комбіновані знаки), тож рахуємо готовий текст; перевіряти більше ніж на 2 символи
        // понад вільне місце немає сенсу — так довга вставка не перебирається повністю.
        let room = max(0, limit - prefix.count - suffix.count)
        var fitting = min(insertion.count, room + 2)
        while fitting > 0, (prefix + insertion.prefix(fitting) + suffix).count > limit {
            fitting -= 1
        }
        let inserted = String(insertion.prefix(fitting))

        if fitting == insertion.count, !isSnapped, !joinsNewlines { return .accept }
        if inserted.isEmpty, target.length == 0 { return .reject }
        return .replace(text: prefix + inserted + suffix, cursor: target.location + (inserted as NSString).length)
    }

    /// Правка в обхід делегата (складання IME, диктування): змінений шматок — між спільним початком
    /// і кінцем. Лише `.accept` або `.replace`: якщо не влазить нічого — `old` з курсором на місці правки.
    static func edit(from old: String, to new: String) -> SwitchNameEdit {
        edit(from: old, to: new, maxLength: maxLength, keepsNewlines: false)
    }

    fileprivate static func edit(from old: String, to new: String, maxLength: Int, keepsNewlines: Bool) -> SwitchNameEdit {
        let oldCharacters = Array(old)
        let newCharacters = Array(new)
        let common = min(oldCharacters.count, newCharacters.count)
        var head = 0
        while head < common, oldCharacters[head] == newCharacters[head] { head += 1 }
        var tail = 0
        while tail < common - head,
              oldCharacters[oldCharacters.count - 1 - tail] == newCharacters[newCharacters.count - 1 - tail] {
            tail += 1
        }
        let range = NSRange(
            location: String(oldCharacters[..<head]).utf16.count,
            length: String(oldCharacters[head..<(oldCharacters.count - tail)]).utf16.count
        )
        let replacement = String(newCharacters[head..<(newCharacters.count - tail)])
        // Різниця двох текстів нічого не каже про намір, тож без винятку для одного слова — лише обрізання.
        let result = edit(
            old, range: range, replacement: replacement,
            maxLength: maxLength, keepsNewlines: keepsNewlines, allowsNewlineFinish: false, keepsWordsWhole: false
        )
        return result == .reject ? .replace(text: old, cursor: range.location) : result
    }

    /// Слово замість слова (автовиправлення, підказка-доповнення) або вставка одного слова з кінцевим
    /// пробілом (підказка наступного слова).
    private static func isWordEdit(replacing replaced: String, with insertion: String) -> Bool {
        let word = insertion.last == " " ? insertion.dropLast() : Substring(insertion)
        guard !word.isEmpty, !word.contains(where: \.isWhitespace) else { return false }
        if replaced.isEmpty { return insertion.last == " " }
        return !replaced.contains(where: \.isWhitespace)
    }

    private static func joiningNewlines(_ text: String) -> String {
        var joined = ""
        var previousIsNewline = false
        for character in text {
            if character.isNewline {
                if !previousIsNewline { joined.append(" ") }
                previousIsNewline = true
            } else {
                joined.append(character)
                previousIsNewline = false
            }
        }
        return joined
    }
}
