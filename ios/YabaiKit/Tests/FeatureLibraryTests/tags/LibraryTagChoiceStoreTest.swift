import CoreDatabase
import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryTagChoiceStoreTest {
  @Test("stored STUMP tag choices are hidden and retained")
  func removedSourceChoices() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = LibraryTagChoiceDao(database: db)
    let hidden = LibraryTagChoiceEntity(
      sourceType: "STUMP", field: "TAG", tagKey: "japan", kind: "PLACE", region: "ASIA",
      chosenAtEpochMillis: 1)
    try await dao.putChoices(choices: [hidden])
    let store = DatabaseLibraryTagChoiceStore(dao: dao)
    var visible = store.sortings.makeAsyncIterator()
    #expect(try await visible.next()?.isEmpty == true)
    var raw = dao.observeChoices().makeAsyncIterator()
    #expect(try await raw.next() == [hidden])
  }

  @Test("a stored choice reads back by source, case aside") func test1() throws {
    let rows = [
      LibraryTagSortChange(
        field: LibraryTagField.TAG, name: "Hollywood",
        choice: LibraryTagChoice(kind: LibraryTagKind.THEME)),
      LibraryTagSortChange(
        field: LibraryTagField.TAG, name: "Kosovo",
        choice: LibraryTagChoice(kind: LibraryTagKind.PLACE, region: LibraryPlaceRegion.EUROPE)),
      LibraryTagSortChange(
        field: LibraryTagField.LOCATION, name: "Gotham City",
        choice: LibraryTagChoice(kind: LibraryTagKind.PLACE, region: LibraryPlaceRegion.MADE_UP)),
    ].map { $0.toEntity(source: SourceType.GRIMMORY, chosenAtEpochMillis: 1) }

    let sorting = rows.toLibraryTagSortings()[SourceType.GRIMMORY]!

    libraryAssertEqual("hollywood", rows.first!.tagKey)
    libraryAssertEqual(LibraryTagKind.THEME, sorting.kindOf("HOLLYWOOD"))
    libraryAssertEqual(LibraryPlaceRegion.EUROPE, sorting.regionOfTag("kosovo"))
    libraryAssertEqual(LibraryPlaceRegion.MADE_UP, sorting.regionOfLocation("gotham city"))
  }

  @Test("only a place keeps a region, and a Location without one is Elsewhere") func test2() throws
  {
    let time = LibraryTagSortChange(
      field: LibraryTagField.TAG, name: "1930s",
      choice: LibraryTagChoice(kind: LibraryTagKind.ERA, region: LibraryPlaceRegion.ASIA)
    )
    .toEntity(source: SourceType.KAVITA, chosenAtEpochMillis: 1)
    let location = LibraryTagSortChange(
      field: LibraryTagField.LOCATION, name: "Tokyo",
      choice: LibraryTagChoice(kind: LibraryTagKind.THEME)
    )
    .toEntity(source: SourceType.KAVITA, chosenAtEpochMillis: 1)

    libraryAssertNil(time.region)
    libraryAssertEqual(LibraryTagKind.PLACE.rawValue, location.kind)
    libraryAssertEqual(LibraryPlaceRegion.ELSEWHERE.rawValue, location.region)
  }

  @Test("rows naming something the app no longer knows are skipped") func test3() throws {
    let rows = [
      LibraryTagChoiceEntity(
        sourceType: "GONE", field: "TAG", tagKey: "japan", kind: "PLACE", region: "ASIA",
        chosenAtEpochMillis: 1),
      LibraryTagChoiceEntity(
        sourceType: "KAVITA", field: "TAG", tagKey: "japan", kind: "SOMEWHERE", region: nil,
        chosenAtEpochMillis: 1),
      LibraryTagChoiceEntity(
        sourceType: "KAVITA", field: "TAG", tagKey: "espionage", kind: "THEME", region: nil,
        chosenAtEpochMillis: 1),
    ]

    let sortings = rows.toLibraryTagSortings()

    libraryAssertEqual([SourceType.KAVITA], sortings.keys)
    libraryAssertEqual(["espionage"], sortings[SourceType.KAVITA]!.tags.keys)
  }
}
