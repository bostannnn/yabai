import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

/// [computeLibraryWindowBadges] must produce, for the grid roots in a window, the same badge state the
/// full [LibraryDerivedStateComputer] recompute produces — otherwise overlaying the window badges onto
/// the (late) recompute maps would flip a badge when the recompute lands. Fed the exact roots / members
/// the computer derives (via [LibrarySourceIndex]) so the only thing under test is the window function's
/// composition of the shared rollups.
final class LibraryWindowBadgesTest {
  private lazy var libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
  private lazy var libraries = [
    Library(
      id: libraryId, sourceType: SourceType.KAVITA, title: "Kavita Comics",
      contentType: LibraryContentType.COMICS)
  ]

  // "akira": both issues finished + rated -> Finished container progress + average rating badge.
  private lazy var akiraOne = issue(id: "k-1", seriesKey: "akira", title: "Akira 1")
  private lazy var akiraTwo = issue(id: "k-2", seriesKey: "akira", title: "Akira 2")

  // "blame": issue 1 in progress, issue 2 unread -> no completed-series progress, no rating badge.
  private lazy var blameOne = issue(id: "k-3", seriesKey: "blame", title: "Blame 1")
  private lazy var blameTwo = issue(id: "k-4", seriesKey: "blame", title: "Blame 2")

  private lazy var items = [akiraOne, akiraTwo, blameOne, blameTwo]

  private lazy var progressByItemId = ModelStringMap([
    (
      akiraOne.id,
      ItemProgressSummary(
        label: "Finished", fraction: 1, lastReadAtEpochMillis: 10, isFinished: true)
    ),
    (
      akiraTwo.id,
      ItemProgressSummary(
        label: "Finished", fraction: 1, lastReadAtEpochMillis: 20, isFinished: true)
    ), (blameOne.id, ItemProgressSummary(label: "50%", fraction: 0.5, lastReadAtEpochMillis: 30)),
  ])
  private lazy var ratingByItemId = ModelStringMap([(akiraOne.id, 8), (akiraTwo.id, 10)])
  private lazy var downloadedItemIds = ModelStringSet([akiraOne.id])

  private func computerInput() -> LibraryDerivedStateInput {
    return LibraryDerivedStateInput(
      selectedSource: SourceType.KAVITA, libraries: libraries, items: items,
      selectedLibrarySortMode: LibrarySortMode.LAST_READ, progressByItemId: progressByItemId,
      ratingByItemId: ratingByItemId, downloadedRemoteItemIds: downloadedItemIds)
  }

  private func windowBadges() throws -> LibraryWindowBadges {
    let index = try LibrarySourceIndex.build(libraries: libraries, items: items)
    let rootItems = index.sourceItems(
      selectedSource: SourceType.KAVITA, selectedKavitaSeriesKey: nil, selectedStumpSeriesKey: nil)
    let issuesBySeriesKey = index.issueGroupsFor(SourceType.KAVITA)
    return computeLibraryWindowBadges(
      source: SourceType.KAVITA, rootItems: rootItems, issuesBySeriesKey: issuesBySeriesKey,
      memberItems: issuesBySeriesKey.values.flatMap { $0 }, progressByItemId: progressByItemId,
      ratingByItemId: ratingByItemId, downloadedItemIds: downloadedItemIds,
      locallyAvailableItemIds: downloadedItemIds, downloadingItemIds: ModelStringSet())
  }

  @Test("window badges match the recompute for every grid root") func test0() throws {
    let derived = try LibraryDerivedStateComputer().compute(computerInput())
    let window = try windowBadges()
    let rootIds = derived.sourceItems.map(\.id).asModelSet()
    #expect(rootIds.isEmpty == false)

    libraryAssertEqual(
      derived.displayProgressByItemId.onlyKeys(rootIds),
      window.displayProgressByItemId.onlyKeys(rootIds))
    libraryAssertEqual(
      derived.displayRatingByItemId.onlyKeys(rootIds),
      window.displayRatingByItemId.onlyKeys(rootIds))
    // Download availability for the grid roots (the computer additionally evaluates raw issue ids,
    // which the grid never renders, so compare the root-scoped entries).
    libraryAssertEqual(
      derived.remoteDownloadActionAvailability.downloadableItemIds.filter { rootIds.contains($0) }
        .asModelSet(),
      window.downloadActionAvailability.downloadableItemIds)
    libraryAssertEqual(
      derived.remoteDownloadActionAvailability.deletableDownloadedItemIds.filter {
        rootIds.contains($0)
      }.asModelSet(),
      window.downloadActionAvailability.deletableDownloadedItemIds)
  }

  @Test("withWindowBadges fills empty base maps and unions download sets, base wins for progress")
  func test1() throws {
    let base = LibraryItemActionContext(
      progressByItemId: ModelStringMap([("i1", ItemProgressSummary(label: "Base", fraction: 0.5))]),
      locallyAvailableItemIds: ModelStringSet(), downloadableItemIds: ModelStringSet(),
      deletableDownloadedItemIds: ModelStringSet(), downloadingItemIds: ModelStringSet())
    let window = LibraryWindowBadges(
      displayProgressByItemId: ModelStringMap([
        ("i1", ItemProgressSummary(label: "Window", fraction: 1, isFinished: true)),
        ("i2", ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true)),
      ]),
      downloadActionAvailability: RemoteDownloadActionAvailability(
        deletableDownloadedItemIds: ModelStringSet(["i2"])),
      locallyAvailableItemIds: ModelStringSet(["i2"]))

    let effective = base.withWindowBadges(window)

    // Base (the late recompute) wins where $0 already has a value; the window fills the gaps.
    libraryAssertEqual("Base", effective.progressByItemId["i1"]?.label)
    libraryAssertEqual("Finished", effective.progressByItemId["i2"]?.label)
    // Download sets union, so the window's early downloaded state shows immediately.
    #expect(effective.locallyAvailableItemIds.contains("i2"))
    #expect(effective.deletableDownloadedItemIds.contains("i2"))
  }

  @Test(
    "finished series container shows finished progress and average rating, partial one shows neither"
  ) func test2() throws {
    let window = try windowBadges()
    let akira = "kavita:series:\(libraryId)::akira"
    let blame = "kavita:series:\(libraryId)::blame"

    #expect(window.displayProgressByItemId[akira]?.isComplete == true)
    libraryAssertEqual(20, window.displayProgressByItemId[akira]?.lastReadAtEpochMillis)
    libraryAssertEqual("Avg 4.5", window.displayRatingByItemId[akira]?.label)

    libraryAssertNil(window.displayProgressByItemId[blame])
    libraryAssertNil(window.displayRatingByItemId[blame])
  }

  private func issue(
    id: String,
    seriesKey: String,
    title: String
  ) -> ReadableItem {
    return ReadableItem(
      id: "kavita:item:\(id)", sourceType: SourceType.KAVITA, libraryId: libraryId, remoteId: id,
      remoteFileType: seriesKey, title: title, format: FormatType.CBZ,
      comicMetadata: ComicMetadata(series: seriesKey.capitalized, issueTitle: title))
  }
}
