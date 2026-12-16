import Testing
@testable import Switcher

/// Назва чи примітка з самих пробілів і переносів — не зміна для «Скасувати» й змаху вниз (рішення 2026-12-14): так їх
/// і не збережуть, тож панелі «Не зберігати» немає. Текст із пробілами по краях — зміна.
struct NewSwitchFormBlankTextTests {
    @Test(arguments: [" ", "   ", "\n", " \n\t "])
    func blankNameOrNoteDoesNotConfirmCancel(blank: String) {
        var named = NewSwitchForm()
        named.name = blank
        #expect(named.confirmsCancel == false)

        var noted = NewSwitchForm()
        noted.note = blank
        #expect(noted.confirmsCancel == false)
    }

    @Test func textWithSpacesAroundConfirmsCancel() {
        var named = NewSwitchForm()
        named.name = "  Газ  "
        #expect(named.confirmsCancel)

        var noted = NewSwitchForm()
        noted.note = "\nНа кухні "
        #expect(noted.confirmsCancel)
    }
}
