import Foundation
import Testing

@testable import CoreModel

struct LibraryTagSortingTest {

  private var items: [ReadableItem] {
    [
      book("1", "Hollywood", "United States", "1970s"), book("2", "hollywood", "Kosovo"),
      book("3", "Espionage").copy {
        $0.comicMetadata = ComicMetadata(locations: ["Tokyo", "Gotham City"])
      },
    ]
  }
  private func book(_ id: String, _ tags: String...) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: .KAVITA, libraryId: "1", title: "Book \(id)", format: .EPUB,
      bookMetadata: BookMetadata(tags: tags))
  }

  @Test("entries count books, carry the app's guess and wait as new until sorted")
  func case1() throws {
    let entries = libraryTagEntries(items, LibraryTagSorting())
    let hollywood = try #require(entries.first)
    #expect(hollywood.name == "Hollywood")
    #expect(hollywood.count == 2)
    #expect(hollywood.isNew)
    #expect(hollywood.guess == LibraryTagChoice(kind: .PLACE, region: .AMERICAS))
    #expect(hollywood.shownAs == LibraryTagChoice(kind: .THEME))
    #expect(entries.first { $0.name == "Kosovo" }?.guess == nil)
    #expect(entries.first { $0.name == "1970s" }?.guess == LibraryTagChoice(kind: .ERA))
    let tokyo = try #require(entries.first { $0.field == .LOCATION && $0.name == "Tokyo" })
    #expect(tokyo.guess == LibraryTagChoice(kind: .PLACE, region: .ASIA))
    let gotham = try #require(entries.first { $0.name == "Gotham City" })
    #expect(gotham.guess == nil)
    #expect(gotham.shownAs == LibraryTagChoice(kind: .PLACE, region: .ELSEWHERE))
  }
  @Test("accepting takes the guess, and a tag without one stays in About")
  func case2() throws {
    let entries = libraryTagEntries(items, LibraryTagSorting())
    let sorting = LibraryTagSorting().with(entries.map { $0.acceptChange() })
    #expect(sorting.kindOf("hollywood") == .PLACE)
    #expect(sorting.regionOfTag("Hollywood") == .AMERICAS)
    #expect(sorting.kindOf("1970s") == .ERA)
    #expect(sorting.kindOf("Kosovo") == .THEME)
    #expect(sorting.regionOfLocation("Tokyo") == .ASIA)
    #expect(sorting.regionOfLocation("Gotham City") == .ELSEWHERE)
    #expect(!libraryTagEntries(items, sorting).contains { $0.isNew })
    #expect(sorting.hasPlacesOrTimes)
  }
  @Test("your choice replaces the guess, and only a place keeps a region")
  func case3() throws {
    let sorting = LibraryTagSorting().with([
      LibraryTagSortChange(
        field: .TAG, name: "Hollywood", choice: LibraryTagChoice(kind: .THEME, region: .AMERICAS)),
      LibraryTagSortChange(
        field: .TAG, name: "Kosovo", choice: LibraryTagChoice(kind: .PLACE, region: .EUROPE)),
    ])
    #expect(sorting.choiceOf(.TAG, "HOLLYWOOD") == LibraryTagChoice(kind: .THEME))
    #expect(sorting.regionOfTag("kosovo") == .EUROPE)
    #expect(libraryTagEntries(items, sorting).first?.choice == LibraryTagChoice(kind: .THEME))
    #expect(sorting.choiceOf(.LOCATION, "Tokyo") == nil)
  }
  @Test("nothing sorted as a place or a time yet")
  func case4() throws {
    #expect(!LibraryTagSorting().hasPlacesOrTimes)
    let about = LibraryTagSorting().with([
      LibraryTagSortChange(field: .TAG, name: "Hollywood", choice: LibraryTagChoice(kind: .THEME))
    ])
    #expect(!about.hasPlacesOrTimes)
  }
}
