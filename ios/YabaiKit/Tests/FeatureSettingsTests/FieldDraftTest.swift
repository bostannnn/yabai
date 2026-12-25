import Testing
@testable import FeatureSettings

@Suite @MainActor struct FieldDraftTest {
  @Test func quickKeysOutrunTheAppWithoutLosingLetters() {
    let draft = FieldDraft("http")
    var app: [String] = []
    for text in ["http:", "http:/", "http://"] { draft.type(text) { app.append($0) } }
    // The app answers the first two keys after the third was typed.
    draft.receive(app[0])
    #expect(draft.text == "http://")
    draft.receive(app[1])
    #expect(draft.text == "http://")
    draft.type("http://b") { app.append($0) }
    draft.receive(app[2])
    draft.receive(app[3])
    #expect(draft.text == "http://b")
    #expect(app == ["http:", "http:/", "http://", "http://b"])
  }

  @Test func aSkippedAnswerIsNotTakenForTheAppsOwnChange() {
    let draft = FieldDraft("")
    for text in ["a", "ab", "abc"] { draft.type(text) { _ in } }
    draft.receive("abc")
    #expect(draft.text == "abc")
    // Nothing is owed any more, so an older text is news: the saved server came back.
    draft.receive("a")
    #expect(draft.text == "a")
  }

  @Test func theAppsOwnChangeReplacesTheDraft() {
    let draft = FieldDraft("https://books.example")
    draft.type("https://books.exampl") { _ in }
    draft.receive("https://books.example")
    #expect(draft.text == "https://books.example")
    let password = FieldDraft("")
    password.type("fixture") { _ in }
    password.receive("fixture")
    password.receive("")
    #expect(password.text.isEmpty)
  }

  @Test func theSameTextIsNotSentTwice() {
    let draft = FieldDraft("reader")
    var sent = 0
    draft.type("reader") { _ in sent += 1 }
    #expect(sent == 0)
  }
}
