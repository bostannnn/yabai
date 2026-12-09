import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryCoverPreloadTargetsTest {
  @Test("kavita targets include series containers and child issues") func test0() throws {
    let issue1 = kavitaIssue(id: "1")
    let issue2 = kavitaIssue(id: "2")

    let targets = try buildLibraryCoverPreloadTargets(
      libraries: [Library(id: "kavita:library:1", sourceType: SourceType.KAVITA, title: "Comics")],
      items: [issue1, issue2], sourceType: SourceType.KAVITA)

    libraryAssertEqual(
      ["kavita:series:kavita:library:1::series-1", issue1.id, issue2.id],
      targets.map(\.id))
  }

  @Test("grimmory targets include synced books") func test1() throws {
    let book = ReadableItem(
      id: "grimmory:item:1", sourceType: SourceType.GRIMMORY, libraryId: "grimmory:library:1",
      remoteId: "1", title: "Book", format: FormatType.EPUB)

    let targets = try buildLibraryCoverPreloadTargets(
      libraries: [
        Library(id: "grimmory:library:1", sourceType: SourceType.GRIMMORY, title: "Books")
      ], items: [book], sourceType: SourceType.GRIMMORY)

    libraryAssertEqual([book.id], targets.map(\.id))
  }
}

private func kavitaIssue(
  id: String
) -> ReadableItem {
  return ReadableItem(
    id: "kavita:item:\(id)", sourceType: SourceType.KAVITA, libraryId: "kavita:library:1",
    remoteId: id, remoteFileType: "series-1", title: "Issue \(id)", format: FormatType.CBZ,
    comicMetadata: ComicMetadata(series: "Series", issueTitle: "Issue \(id)", issueNumber: id))
}
