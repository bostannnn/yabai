import Testing

@testable import CoreModel

/// The owner's word for both apps: "make both forgiving". The cases are Android's (LibrarySearchIndexTest,
/// LibrarySearchMatchesTest).
struct SearchAccentsTest {
  private func book(_ title: String, author: String? = nil, tags: [String] = []) -> ReadableItem {
    ReadableItem(id: title, sourceType: .GRIMMORY, libraryId: "lib", title: title, format: .EPUB,
      bookMetadata: BookMetadata(author: author, tags: tags))
  }

  @Test("accents don't count, whichever side has them", arguments: [
    ("cafe", "Café"), ("CAFÉ", "cafe"), ("cafe\u{301}", "Café"), ("café", "Cafe\u{301}"), ("pokemon", "Pokémon"),
    ("елка", "Ёлка"), ("чайка", "Чаика"), ("istanbul", "İstanbul"), ("ガンダム", "ｶﾞﾝﾀﾞﾑ"), ("strasse", "Strasse"),
  ])
  func found(query: String, title: String) {
    #expect(applyLibrarySearch(items: [book("Other"), book(title)], query: query).map(\.title) == [title])
  }

  @Test func otherLettersStillCount() {
    #expect(applyLibrarySearch(items: [book("Café")], query: "cave").isEmpty)
    #expect(applyLibrarySearch(items: [book("Straße")], query: "strase").isEmpty)
  }

  @Test("the best match still comes first: title, start of a word, inside a word, author, tag")
  func order() {
    let items = [book("Tag", tags: ["Café"]), book("Night", author: "Café"), book("Decafé"), book("Café Noir"), book("CAFÉ")]
    #expect(applyLibrarySearch(items: items, query: "cafe").map(\.title) == ["CAFÉ", "Café Noir", "Decafé", "Night", "Tag"])
  }

  @Test("a reason and a suggestion ignore accents, and the marks keep their place")
  func reasons() throws {
    let item = book("Notes", tags: ["Café life"])
    #expect(librarySearchSnippet(item, "cafe") == LibrarySearchSnippet(text: "Café life", matches: [0..<4], source: .TAG))
    #expect(try librarySearchTagSuggestions([item], "cafe", LibraryTagSorting()).map(\.chip.value) == ["Café life"])
    let story = item.copy { $0.description = "Ein Käfer im İstanbul der Zwanziger." }
    #expect(librarySearchSnippet(story, "istanbul")?.matches == [13..<21])
  }

  @Test("a smart list still tells the two tags apart, as on Android")
  func rules() {
    let context = ListRuleContext(nowEpochMillis: 0, readingStatus: { _ in .NOT_STARTED },
      lastReadAtEpochMillis: { _ in nil }, isDownloaded: { _ in false })
    let rule = ListRule(field: .Tag, operator: .AnyOf, values: ["cafe"])
    #expect(!rule.matches(book("Notes", tags: ["Café"]), context))
    #expect(rule.matches(book("Notes", tags: ["CAFE"]), context))
  }
}
