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
struct EpubNoteNavigationRequest: EpubNavigationRequest { var id: Int; var link: EpubLink }
struct EpubLocatorNavigationRequest: EpubNavigationRequest { var id: Int; var locator: EpubLocator }
func epubNoteReturnLabel(_ page: Int) -> String { page > 0 ? "Back to page \(page)" : "Back to where you were" }
let EpubNoteMarkGroup = "note-jump"
let EpubNoteMarkDelayMillis: Int64 = 300
let EpubNoteMarkMillis: Int64 = 1_600
