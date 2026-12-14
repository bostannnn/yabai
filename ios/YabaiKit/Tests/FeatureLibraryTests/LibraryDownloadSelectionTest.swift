import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryDownloadSelectionTest {
  @Test("a paged grid keeps picks whose page was dropped") func test0() throws {
    // Picked A and Z, then jumped on the rail: the loaded window is now M-P, and P just finished downloading.
    let selection = sanitizeLibraryDownloadSelection(
      selectedIds: ["A", "Z", "P"], renderedIds: ModelStringSet(["M", "N", "O", "P"]),
      selectableIds: ModelStringSet(["M", "N", "O"]), isPaged: true)

    libraryAssertEqual(["A", "Z"], selection)
  }

  @Test("an in-memory grid drops picks it no longer renders") func test1() throws {
    let selection = sanitizeLibraryDownloadSelection(
      selectedIds: ["A", "Z"], renderedIds: ModelStringSet(["A", "B"]),
      selectableIds: ModelStringSet(["A", "B"]), isPaged: false)

    libraryAssertEqual(["A"], selection)
  }

  @Test("toggling a card in a paged window keeps the picks outside it") func test2() throws {
    libraryAssertEqual(
      ["N", "A", "Z"],
      orderLibraryDownloadSelection(
        selectedIds: ModelStringSet(["A", "Z", "N"]), renderedIds: ["M", "N", "O"], isPaged: true))
    libraryAssertEqual(
      ["N"],
      orderLibraryDownloadSelection(
        selectedIds: ModelStringSet(["A", "Z", "N"]), renderedIds: ["M", "N", "O"], isPaged: false))
  }

  @Test("select all in a paged view covers the whole view, not the loaded window") func test3()
    throws
  {
    let window = [item(id: "M"), item(id: "N")]
    let wholeView = [item(id: "A"), item(id: "M"), item(id: "N"), item(id: "Z")]

    libraryAssertEqual(
      ["M", "N", "A", "Z"],
      libraryDownloadSelectableItems(
        screenSelectableItems: window, viewDownloadableItems: wholeView, isPaged: true
      ).map(\.id))
    // Before the recompute lands the view list is empty and the window is all there is.
    libraryAssertEqual(
      ["M", "N"],
      libraryDownloadSelectableItems(
        screenSelectableItems: window, viewDownloadableItems: [], isPaged: true
      ).map(\.id))
    libraryAssertEqual(
      ["M", "N"],
      libraryDownloadSelectableItems(
        screenSelectableItems: window, viewDownloadableItems: wholeView, isPaged: false
      ).map(\.id))
    libraryAssertEqual(
      ["A", "M", "N", "Z"],
      libraryDownloadSelectableItems(
        screenSelectableItems: nil, viewDownloadableItems: wholeView, isPaged: true
      ).map(\.id))
  }

  private func item(id: String) -> ReadableItem {
    return ReadableItem(
      id: id, sourceType: SourceType.KAVITA, libraryId: "kavita:library:1", remoteId: id, title: id,
      format: FormatType.CBZ)
  }
}
