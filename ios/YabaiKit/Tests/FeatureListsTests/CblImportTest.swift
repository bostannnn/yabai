import CoreModel
import Testing

@testable import FeatureLists

struct CblImportTest {
  let cbl = """
    <?xml version="1.0"?>
    <ReadingList xmlns:xsd="http://www.w3.org/2001/XMLSchema">
      <Name>Eclipse War &amp; After</Name>
      <Books>
        <Book Series="The Long Eclipse" Number="1" Volume="2016" Year="2016"><Id>a</Id></Book>
        <Book Number="007" Series="Neon Ronin" Volume="2020" Year="2020" />
        <Book Series="Harbor Lights" Number="3" />
        <Book Series="No number" />
      </Books>
    </ReadingList>
    """
  @Test("a cbl gives its name and its issues in order") func parse() {
    let list = parseCbl(cbl)
    #expect(list?.name == "Eclipse War & After")
    #expect(
      list?.books.map { ListsPair($0.series, $0.number) } == [
        ListsPair("The Long Eclipse", "1"), ListsPair("Neon Ronin", "007"),
        ListsPair("Harbor Lights", "3"),
      ])
    #expect(parseCbl("<html>not a reading list</html>") == nil)
  }
  @Test("issues are matched by series and number from any source, the rest kept in their place")
  func match() throws {
    func comic(
      _ id: String, _ series: String, _ number: String, _ source: SourceType, _ year: Int? = nil
    ) -> ReadableItem {
      ReadableItem(
        id: id, sourceType: source, libraryId: "lib", title: "\(series) \(number)", format: .CBZ,
        kind: .COMIC, publishedYear: year,
        comicMetadata: ComicMetadata(series: series, issueNumber: number))
    }
    let imported = matchCbl(
      try #require(parseCbl(cbl)),
      [
        comic("k1", "Long Eclipse (2016)", "1", .KAVITA, 2016),
        comic("k1-old", "Long Eclipse", "1", .KAVITA, 1990), comic("s7", "Neon Ronin", "7", .GRIMMORY),
      ], fallbackName: "file")
    #expect(imported.items.map(\.id) == ["k1", "s7", "cbl:harborlights#3"])
    #expect(imported.summary == "Imported 2 of 3 issues; 1 isn't in your library")
    #expect(imported.items.last?.title == "Harbor Lights #3")
    let books = imported.items.enumerated().map { index, item in
      UserListBook(
        entry: item.toUserListEntry(position: index, addedAtEpochMillis: 0),
        item: item.id.hasPrefix("cbl:") ? nil : item, progress: nil)
    }
    #expect(books.summaryLine() == "3 books · 1 missing")
    #expect([books[2], books[1]].nextToRead()?.entry.itemId == "s7")
  }
  @Test("issue numbers match whatever their padding") func numbers() {
    #expect(numberKey("007") == "7")
    #expect(numberKey("7.0") == "7")
    #expect(numberKey("07.50") == "7.5")
    #expect(numberKey("000") == "0")
  }
  @Test("Added: empty CBL Volume uses Kotlin agreement")
  func emptyCblVolumeUsesKotlinAgreement() throws {
    let parsed = try #require(
      parseCbl(
        "<ReadingList><Books><Book Series=\"Saga\" Number=\"1\" Volume=\"\" /></Books></ReadingList>"
      ))
    let library = [
      ReadableItem(
        id: "grimmory:1", sourceType: .GRIMMORY, libraryId: "lib", title: "Saga #1", format: .CBZ,
        kind: .COMIC, comicMetadata: ComicMetadata(series: "Saga", issueNumber: "1")),
      ReadableItem(
        id: "kavita:1", sourceType: .KAVITA, libraryId: "lib", title: "Saga #1", format: .CBZ,
        kind: .COMIC, comicMetadata: ComicMetadata(series: "Saga", volume: "2020", issueNumber: "1")
      ),
    ]
    #expect(matchCbl(parsed, library, fallbackName: "file").items.map(\.id) == ["kavita:1"])
  }
  @Test("Added: CBL UTF-8 BOM") func bom() { #expect(parseCbl("\u{FEFF}" + cbl) == parseCbl(cbl)) }
  @Test("Added: CBL entity in book and list titles") func entity() throws {
    let parsed = try #require(
      parseCbl(
        "<ReadingList><Name>War &amp; Peace</Name><Books><Book Series=\"A &amp; B\" Number=\"1\"/></Books></ReadingList>"
      ))
    #expect(parsed.name == "War & Peace")
    #expect(parsed.books.first?.series == "A & B")
    #expect(matchCbl(parsed, [], fallbackName: "file").items.first?.title == "A & B #1")
  }
}
