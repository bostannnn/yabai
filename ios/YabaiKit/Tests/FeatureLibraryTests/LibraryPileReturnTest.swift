import CoreModel
import Foundation
import Testing
@testable import FeatureLibrary

struct LibraryPileReturnTest {
  private let source = SourceType.KAVITA
  private let left = LibraryFilterState(libraries: ["manga"], fileLocations: [.LOCAL],
    readingStatuses: [.NOT_STARTED], genres: ["Noir"])
  private var inProgress: LibraryFilterState { left.withView(.InProgress, source: source) }

  private func open() -> LibraryPileReturn {
    var back = LibraryPileReturn()
    back.opened(source: source, from: left)
    back.picked(source: source, before: left, now: inProgress)
    return back
  }

  @Test func backBringsTheWholeViewThatWasLeftAndKeepsTheFiltersPickedSince() {
    var back = open()
    #expect(back.before(source: source, now: inProgress) == left)
    let narrowed = inProgress.copy { $0.genres = ["Drama"] }
    back.picked(source: source, before: inProgress, now: narrowed)
    let expected = left.copy { $0.genres = ["Drama"] }
    #expect(back.before(source: source, now: narrowed) == expected)
    #expect(back.before(source: .LOCAL, now: inProgress) == nil)
    #expect(libraryInProgress(source: source, filters: narrowed, viewCounts: [:], onPile: 0,
                              pileReturn: back)?.filters == expected)
  }

  @Test func anotherViewForgetsItAndInProgressPickedInTheMenuHasNoWayBack() {
    var back = open()
    back.picked(source: source, before: inProgress, now: .init())
    #expect(back.before(source: source, now: inProgress) == nil)
    back = open()
    back.picked(source: source, before: .init(), now: LibraryFilterState().withView(.InProgress, source: source))
    #expect(back.before(source: source, now: inProgress) == nil)
  }

  @Test func itOutlivesTheAppsProcessOnePlaceForEachLibrary() throws {
    var back = open()
    back.opened(source: .LOCAL, from: .init())
    let restored = try JSONDecoder().decode(LibraryPileReturn.self, from: JSONEncoder().encode(back))
    #expect(restored.before(source: source, now: inProgress) == left)
    #expect(restored.before(source: .LOCAL, now: .init()) == LibraryFilterState())
    #expect(restored.before(source: .GRIMMORY, now: inProgress) == nil)
  }

  @Test func libraryIDsStayLiteralAcrossSceneCoding() throws {
    var back = LibraryPileReturn()
    let both = LibraryFilterState(libraries: ["é", "e\u{301}"])
    back.opened(source: source, from: both)
    let restored = try JSONDecoder().decode(LibraryPileReturn.self, from: JSONEncoder().encode(back))
    #expect(restored.before(source: source, now: .init())?.libraries.count == 2)
  }
}
