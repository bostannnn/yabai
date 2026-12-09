import Testing
@testable import FeatureReaderEPUB

struct EpubFootnotesFixRound1Tests {
    @Test("Fix round 1: fallback decodes Latin-1 and Greek named entities")
    func fixRound1ReviewNamedEntities() {
        let html = "<html><body><p id='fn1'>1. Fran&ccedil;ois, Espa&ntilde;a, &alpha;.</p></body></html>"
        #expect(extractNoteTextFromDocument(html, targetId: "fn1") == nil)
        #expect(extractEpubNoteText(html, targetId: "fn1") == "1. François, España, α.")
    }

    @Test("Fix round 1: fallback decodes symbols case-sensitively and preserves unknown and numeric entities")
    func fixRound1SymbolsAndUnknownEntities() {
        let html = "<p id='fn1'>1. &Omega; &omega; &le; &frac12; &deg; &apos; &zzz; &OMEGA; &#65; &#x42; &#X43;.</p>"
        #expect(extractNoteTextFromDocument(html, targetId: "fn1") == nil)
        #expect(extractEpubNoteText(html, targetId: "fn1") == "1. Ω ω ≤ ½ ° ' &zzz; &OMEGA; A B C.")
    }

    @Test("Fix round 1: fallback keeps greater-than inside double-quoted attributes")
    func fixRound1ReviewDoubleQuotedAttribute() {
        let html = #"<p id="fn1">1. See <a title="x > 0" href="ref.xhtml">the proof</a><br>below.</p>"#
        #expect(extractNoteTextFromDocument(html, targetId: "fn1") == nil)
        #expect(extractEpubNoteText(html, targetId: "fn1") == "1. See the proof\nbelow.")
    }

    @Test("Fix round 1: fallback keeps greater-than inside single-quoted attributes and skips comments")
    func fixRound1SingleQuotedAttributeAndComment() {
        let html = #"<p id='fn1'>1. See <!-- ignore > and " and <br> --><a title='x > 0 and "positive"' href='ref.xhtml'>the proof</a><br>below.</p>"#
        #expect(extractNoteTextFromDocument(html, targetId: "fn1") == nil)
        #expect(extractEpubNoteText(html, targetId: "fn1") == "1. See the proof\nbelow.")
    }
}
