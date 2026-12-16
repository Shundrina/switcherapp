import Testing
@testable import Switcher

/// Текст панелі «Скасувати» у вікні правила зі змінами (рішення 2026-12-14): нове правило (і нова чернетка у «Новий
/// перемикач») — «Нове нагадування не збережеться.», збережене правило (і вже додана чернетка) — «Зміни в
/// нагадуванні не збережуться.».
struct ReminderDiscardMessageTests {
    @Test func newRuleMessage() {
        #expect(ReminderRuleDraft.discardMessage(isNew: true) == "Нове нагадування не збережеться.")
    }

    @Test func existingRuleMessage() {
        #expect(ReminderRuleDraft.discardMessage(isNew: false) == "Зміни в нагадуванні не збережуться.")
    }
}
