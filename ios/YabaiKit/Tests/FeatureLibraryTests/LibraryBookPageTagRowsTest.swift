import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryBookPageTagRowsTest {
  @Test("tags nobody sorted are About, and sorted ones and Locations go to their rows") func test0()
    throws
  {
    let unsorted = libraryBookPageTagRows(
      genres: ["Historical Fiction"], tags: ["China", "World War II", "Espionage"], locations: [],
      sorting: LibraryTagSorting())
    libraryAssertEqual(
      [
        LibraryBookPageTagRow(row: .ABOUT, values: ["China", "World War II", "Espionage"]),
        LibraryBookPageTagRow(row: .GENRE, values: ["Historical Fiction"]),
      ],
      unsorted)

    let sorting = LibraryTagSorting().with([
      LibraryTagSortChange(
        field: LibraryTagField.TAG, name: "china",
        choice: LibraryTagChoice(kind: LibraryTagKind.PLACE, region: LibraryPlaceRegion.ASIA)),
      LibraryTagSortChange(
        field: LibraryTagField.TAG, name: "World War II",
        choice: LibraryTagChoice(kind: LibraryTagKind.ERA)),
    ])
    let sorted = libraryBookPageTagRows(
      genres: [], tags: ["China", "World War II", "Espionage"], locations: ["Shanghai"],
      sorting: sorting)
    libraryAssertEqual(
      [
        LibraryBookPageTagRow(row: .SET_IN, values: ["China", "Shanghai"]),
        LibraryBookPageTagRow(row: .WHEN, values: ["World War II"]),
        LibraryBookPageTagRow(row: .ABOUT, values: ["Espionage"]),
      ],
      sorted)
  }
}
