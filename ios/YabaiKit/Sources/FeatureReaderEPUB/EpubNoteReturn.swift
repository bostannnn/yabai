import CoreModel

struct EpubNoteReturn: Hashable, Sendable {
    var locator: EpubLocator
    var page: Int
    var progress: Double
    var noteHref: String
    static func == (a: Self, b: Self) -> Bool {
        a.locator == b.locator && a.page == b.page && a.progress.bitPattern == b.progress.bitPattern && textEquals(a.noteHref, b.noteHref)
    }
    func hash(into h: inout Hasher) { h.combine(locator); h.combine(page); h.combine(progress.bitPattern); h.combine(textKey(noteHref)) }
}
extension Optional where Wrapped == EpubNoteReturn {
    /// The way back once the note at `noteHref` opens. A note opened from the notes' own file still leads
    /// back to the passage in the text, not to the note before it.
    func openingNote(_ noteHref: String, from locator: EpubLocator, page: Int, progress: Double) -> EpubNoteReturn {
        let from = epubRemoveFragment(locator.href)
        if var jump = self, textEquals(from, jump.noteHref), !textEquals(from, epubRemoveFragment(jump.locator.href)) {
            jump.noteHref = noteHref
            return jump
        }
        return EpubNoteReturn(locator: locator, page: page, progress: progress, noteHref: noteHref)
    }
}
struct EpubNoteNavigationRequest: EpubNavigationRequest { var id: Int; var link: EpubLink }
struct EpubLocatorNavigationRequest: EpubNavigationRequest { var id: Int; var locator: EpubLocator }
func epubNoteReturnLabel(_ page: Int) -> String { page > 0 ? "Back to page \(page)" : "Back to where you were" }
let EpubNoteMarkGroup = "note-jump"
let EpubNoteMarkDelayMillis: Int64 = 300
let EpubNoteMarkMillis: Int64 = 1_600
