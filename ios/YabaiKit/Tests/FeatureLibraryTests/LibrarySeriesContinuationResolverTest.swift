import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibrarySeriesContinuationResolverTest {
  private let resolver = LibrarySeriesContinuationResolver()

  @Test("the series of an issue is whole and in reading order")
  func wholeSeries() {
    let issues = ["1", "2", "10"].map { issue(id: $0, issueNumber: $0) }
    let book = ReadableItem(
      id: "book", sourceType: .LOCAL, libraryId: "library", title: "A book", format: .EPUB)
    let series = resolver.seriesOf(
      seedItemIds: [issues[1].id, book.id], items: [issues[2], book, issues[1], issues[0]])
    #expect(series == [issues[1].id: issues])
  }

  @Test("next unread after current issue uses canonical issue order") func test0() throws {
    let issueOne = issue(id: "1", issueNumber: "1")
    let issueTwo = issue(id: "2", issueNumber: "2")
    let issueTen = issue(id: "10", issueNumber: "10")

    let nextIssue = resolver.nextUnreadAfter(
      currentItem: issueOne, items: [issueTen, issueTwo, issueOne], progressByItemId: [:])

    libraryAssertEqual(issueTwo, nextIssue)
  }

  @Test("next unread skips completed issues") func test1() throws {
    let issueOne = issue(id: "1", issueNumber: "1")
    let issueTwo = issue(id: "2", issueNumber: "2")
    let issueThree = issue(id: "3", issueNumber: "3")

    let nextIssue = resolver.nextUnreadAfter(
      currentItem: issueOne, items: [issueOne, issueTwo, issueThree],
      progressByItemId: ModelStringMap([
        (issueTwo.id, ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true))
      ]))

    libraryAssertEqual(issueThree, nextIssue)
  }

  @Test("next unstarted skips in progress issues") func test2() throws {
    let issueOne = issue(id: "1", issueNumber: "1")
    let issueTwo = issue(id: "2", issueNumber: "2")
    let issueThree = issue(id: "3", issueNumber: "3")

    let nextIssue = resolver.nextUnstartedAfter(
      currentItem: issueOne, items: [issueOne, issueTwo, issueThree],
      progressByItemId: ModelStringMap([
        (issueTwo.id, ItemProgressSummary(label: "Resume on page 6", fraction: 0.4))
      ]))

    libraryAssertEqual(issueThree, nextIssue)
  }

  @Test("next unstarted bulk lookup uses canonical issue order per series") func test3() throws {
    let alphaOne = issue(id: "alpha-1", issueNumber: "1", seriesKey: "alpha")
    let alphaTwo = issue(id: "alpha-2", issueNumber: "2", seriesKey: "alpha")
    let alphaThree = issue(id: "alpha-3", issueNumber: "3", seriesKey: "alpha")
    let betaOne = issue(id: "beta-1", issueNumber: "1", seriesKey: "beta")
    let betaTwo = issue(id: "beta-2", issueNumber: "2", seriesKey: "beta")

    let nextByCurrentItemId = resolver.nextUnstartedAfterByCurrentItem(
      items: [alphaThree, betaTwo, alphaTwo, betaOne, alphaOne],
      progressByItemId: ModelStringMap([
        (alphaTwo.id, ItemProgressSummary(label: "Resume on page 6", fraction: 0.4))
      ]))

    libraryAssertEqual(alphaThree, nextByCurrentItemId[alphaOne.id])
    libraryAssertEqual(alphaThree, nextByCurrentItemId[alphaTwo.id])
    libraryAssertEqual(betaTwo, nextByCurrentItemId[betaOne.id])
  }

  @Test(
    "next unstarted for items covers only seed series and equals the full lookup filtered to seeds")
  func test4() throws {
    let alphaOne = issue(id: "alpha-1", issueNumber: "1", seriesKey: "alpha")
    let alphaTwo = issue(id: "alpha-2", issueNumber: "2", seriesKey: "alpha")
    let alphaThree = issue(id: "alpha-3", issueNumber: "3", seriesKey: "alpha")
    let betaOne = issue(id: "beta-1", issueNumber: "1", seriesKey: "beta")
    let betaTwo = issue(id: "beta-2", issueNumber: "2", seriesKey: "beta")
    let items = [alphaThree, betaTwo, alphaTwo, betaOne, alphaOne]
    let progress = ModelStringMap([
      (alphaTwo.id, ItemProgressSummary(label: "Resume on page 6", fraction: 0.4))
    ])

    // Seeded with only the active alpha issue: bounded to alpha's series, entry only for the seed.
    let bounded = resolver.nextUnstartedAfterForItems(
      seedItemIds: ModelStringSet([alphaTwo.id]), items: items, progressByItemId: progress)
    libraryAssertEqual(ModelStringMap([(alphaTwo.id, alphaThree)]), bounded)

    // Seeding every item reproduces the full lookup exactly.
    libraryAssertEqual(
      resolver.nextUnstartedAfterByCurrentItem(items: items, progressByItemId: progress),
      resolver.nextUnstartedAfterForItems(
        seedItemIds: items.map(\.id).asModelSet(), items: items, progressByItemId: progress))
  }

  @Test("next unread returns null when series is finished") func test5() throws {
    let issueOne = issue(id: "1", issueNumber: "1")
    let issueTwo = issue(id: "2", issueNumber: "2")

    let nextIssue = resolver.nextUnreadAfter(
      currentItem: issueOne, items: [issueOne, issueTwo],
      progressByItemId: ModelStringMap([
        (issueTwo.id, ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true))
      ]))

    libraryAssertNil(nextIssue)
  }

  @Test("local comic imports can continue by metadata series") func test6() throws {
    let issueOne = issue(
      id: "local-1", issueNumber: "1", sourceType: SourceType.LOCAL, libraryId: "local",
      seriesKey: nil, series: "Akira")
    let issueTwo = issue(
      id: "local-2", issueNumber: "2", sourceType: SourceType.LOCAL, libraryId: "local",
      seriesKey: nil, series: "Akira")

    let nextIssue = resolver.nextUnreadAfter(
      currentItem: issueOne, items: [issueTwo, issueOne], progressByItemId: [:])

    libraryAssertEqual(issueTwo, nextIssue)
  }
}

private func issue(
  id: String,
  issueNumber: String,
  sourceType: SourceType = SourceType.KAVITA,
  libraryId: String = "library",
  seriesKey: String? = "series-1",
  series: String = "Akira"
) -> ReadableItem {
  return ReadableItem(
    id: "\(sourceType.rawValue.lowercased()):item:\(id)", sourceType: sourceType,
    libraryId: libraryId, remoteId: id, isLocalImport: sourceType == SourceType.LOCAL,
    remoteFileType: seriesKey, title: "\(series) \(issueNumber)", format: FormatType.CBZ,
    comicMetadata: ComicMetadata(
      series: series, issueTitle: "Issue \(issueNumber)", issueNumber: issueNumber))
}
