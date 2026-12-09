import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryEmptyReasonTest {
  @Test("a source that was never connected says so before anything else about the source")
  func test1() throws {
    libraryAssertEqual(
      LibraryEmptyReason.SourceNotConnected,
      libraryEmptyReason(
        searchActive: false, filtersActive: false, sourceUnreachable: true, sourceNotConnected: true
      ))
    libraryAssertEqual(
      LibraryEmptyReason.SourceUnreachable,
      libraryEmptyReason(searchActive: false, filtersActive: false, sourceUnreachable: true))
    libraryAssertEqual(
      LibraryEmptyReason.Empty,
      libraryEmptyReason(searchActive: false, filtersActive: false, sourceUnreachable: false))
  }

  @Test("a search or filters that match nothing win over the source state") func test2() throws {
    libraryAssertEqual(
      LibraryEmptyReason.NoSearchMatches,
      libraryEmptyReason(
        searchActive: true, filtersActive: true, sourceUnreachable: false, sourceNotConnected: true)
    )
    libraryAssertEqual(
      LibraryEmptyReason.NoFilterMatches,
      libraryEmptyReason(
        searchActive: false, filtersActive: true, sourceUnreachable: false, sourceNotConnected: true
      ))
  }
}
