import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryItemCardsTest {
  @Test("series browse title prefers issue number and issue title") func test0() throws {
    let item = ReadableItem(
      id: "kavita:item:chapter-1", sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:k-comics", remoteId: "chapter-1",
      title: "Conan the Barbarian (2024)", format: FormatType.CBZ,
      comicMetadata: ComicMetadata(
        series: "Conan the Barbarian (2024)", issueTitle: "Bound in Black Stone", issueNumber: "1"))

    libraryAssertEqual("Issue 1 - Bound in Black Stone", itemSeriesBrowsePrimaryText(item: item))
  }

  @Test("series browse title falls back to issue number without repeating series") func test1()
    throws
  {
    let item = ReadableItem(
      id: "kavita:item:chapter-1", sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:k-comics", remoteId: "chapter-1",
      title: "Conan the Barbarian (2024)", format: FormatType.CBZ,
      comicMetadata: ComicMetadata(
        series: "Conan the Barbarian (2024)", issueTitle: "Conan the Barbarian (2024)",
        issueNumber: "1"))

    libraryAssertEqual("Issue 1", itemSeriesBrowsePrimaryText(item: item))
  }

  @Test("a Kavita volume reads Volume 1, not Issue v1 - Chapter v1") func test2() throws {
    let item = ReadableItem(
      id: "kavita:item:chapter-9", sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:k-manga", remoteId: "chapter-9", title: "Chapter v1",
      format: FormatType.CBZ,
      comicMetadata: ComicMetadata(series: "DEAD Tube", issueTitle: "Chapter v1", issueNumber: "v1")
    )

    libraryAssertEqual("Volume 1", itemSeriesBrowsePrimaryText(item: item))
    libraryAssertEqual("DEAD Tube - Volume 1", itemMixedIssueBrowsePrimaryText(item: item))
  }

  @Test("mixed issue title includes series issue number and issue title") func test3() throws {
    let item = ReadableItem(
      id: "kavita:item:chapter-2", sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:k-comics", remoteId: "chapter-2",
      title: "Dark Knights of Steel 002", format: FormatType.CBZ,
      comicMetadata: ComicMetadata(
        series: "Dark Knights of Steel", issueTitle: "Distant Thunder", issueNumber: "2"))

    libraryAssertEqual(
      "Dark Knights of Steel - Issue 2 - Distant Thunder",
      itemMixedIssueBrowsePrimaryText(item: item))
  }

  @Test("mixed issue title avoids repeating series from issue title") func test4() throws {
    let item = ReadableItem(
      id: "kavita:item:chapter-3", sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:k-comics", remoteId: "chapter-3", title: "Dark Knights of Steel",
      format: FormatType.CBZ,
      comicMetadata: ComicMetadata(
        series: "Dark Knights of Steel",
        issueTitle: "Dark Knights of Steel - Issue 3 - The Gathering Storm", issueNumber: "3"))

    libraryAssertEqual(
      "Dark Knights of Steel - Issue 3 - The Gathering Storm",
      itemMixedIssueBrowsePrimaryText(item: item))
  }

  @Test("remote cover prefetch includes every remote source") func test5() throws {
    #expect(
      shouldPrefetchRemoteCover(
        item: kavitaIssue(id: "chapter-1", title: "Akira 001", seriesKey: "series-7")))
    #expect(
      shouldPrefetchRemoteCover(
        item: stumpIssue(id: "issue-1", title: "Akira 001", seriesKey: "series-7")))
    #expect(
      shouldPrefetchRemoteCover(
        item: ReadableItem(
          id: "grimmory:item:book-1", sourceType: SourceType.GRIMMORY,
          libraryId: "grimmory:library:books", remoteId: "book-1", title: "Grimmory Book",
          format: FormatType.EPUB,
          coverUrl: "https://grimmory.example/api/v1/media/book/book-1/thumbnail")))
    #expect(
      !(shouldPrefetchRemoteCover(
        item: ReadableItem(
          id: "local:item:book-1", sourceType: SourceType.LOCAL, libraryId: "local-imports",
          title: "Local Book", format: FormatType.EPUB))))
  }

  @Test("kavita series container exposes download action") func test6() throws {
    let seriesItem = try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "kavita:library:k-comics::series-7",
      issues: [
        kavitaIssue(id: "chapter-1", title: "Akira 001", seriesKey: "series-7")
      ])
    let actionAvailability = buildRemoteDownloadActionAvailability(
      sourceItems: [seriesItem],
      allItems: [kavitaIssue(id: "chapter-1", title: "Akira 001", seriesKey: "series-7")],
      downloadedItemIds: ModelStringSet(), downloadingItemIds: ModelStringSet())
    let actions = libraryBookFileActions(
      item: seriesItem,
      actionContext: LibraryItemActionContext(
        downloadableItemIds: actionAvailability.downloadableItemIds))

    libraryAssertEqual([LibraryBookFileAction.Download], actions)
  }

  @Test("stump series container exposes delete downloaded action when stored") func test7() throws {
    let seriesItem = try buildSeriesContainer(sourceType: .STUMP, seriesKey: "stump:library:stump-comics::series-7",
      issues: [
        stumpIssue(id: "issue-1", title: "Akira 001", seriesKey: "series-7")
      ])
    let actionAvailability = buildRemoteDownloadActionAvailability(
      sourceItems: [seriesItem],
      allItems: [stumpIssue(id: "issue-1", title: "Akira 001", seriesKey: "series-7")],
      downloadedItemIds: ModelStringSet(["stump:item:issue-1"]),
      downloadingItemIds: ModelStringSet())
    let actions = libraryBookFileActions(
      item: seriesItem,
      actionContext: LibraryItemActionContext(
        deletableDownloadedItemIds: actionAvailability.deletableDownloadedItemIds))

    libraryAssertEqual([LibraryBookFileAction.RemoveDownload], actions)
  }

  @Test("stump series container keeps series cover identity") func test8() throws {
    let seriesCoverUrl = "https://stump.example/api/v2/series/series-7/thumbnail?updated=2"
    let seriesItem = try buildSeriesContainer(sourceType: .STUMP, seriesKey: "stump:library:stump-comics::series-7",
      issues: [
        stumpIssue(
          id: "issue-1", title: "Akira 001", seriesKey: "series-7", seriesCoverUrl: seriesCoverUrl)
      ])

    libraryAssertEqual(seriesCoverUrl, seriesItem.coverUrl)
  }

  @Test("series container exposes issue count") func test9() throws {
    let firstIssue = kavitaIssue(id: "chapter-1", title: "Akira 001", seriesKey: "series-7")
    let secondIssue = kavitaIssue(id: "chapter-2", title: "Akira 002", seriesKey: "series-7")

    let seriesItem = try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "kavita:library:k-comics::series-7", issues: [firstIssue, secondIssue])

    libraryAssertEqual(2, seriesItem.issueCount)
  }

  @Test("partially downloaded series keeps both download and delete actions") func test10() throws {
    let firstIssue = kavitaIssue(id: "chapter-1", title: "Akira 001", seriesKey: "series-7")
    let secondIssue = kavitaIssue(id: "chapter-2", title: "Akira 002", seriesKey: "series-7")
    let seriesItem = try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "kavita:library:k-comics::series-7", issues: [firstIssue, secondIssue])

    let actionAvailability = buildRemoteDownloadActionAvailability(
      sourceItems: [seriesItem], allItems: [firstIssue, secondIssue],
      downloadedItemIds: ModelStringSet([firstIssue.id]), downloadingItemIds: ModelStringSet())

    #expect(actionAvailability.downloadableItemIds.contains(seriesItem.id))
    #expect(actionAvailability.deletableDownloadedItemIds.contains(seriesItem.id))
    libraryAssertEqual(
      [LibraryBookFileAction.Download, LibraryBookFileAction.RemoveDownload],
      libraryBookFileActions(
        item: seriesItem,
        actionContext: LibraryItemActionContext(
          downloadableItemIds: actionAvailability.downloadableItemIds,
          deletableDownloadedItemIds: actionAvailability.deletableDownloadedItemIds)))
  }

  @Test("series container download marks child issues as actively downloading") func test11() throws
  {
    let firstIssue = kavitaIssue(id: "chapter-1", title: "Akira 001", seriesKey: "series-7")
    let secondIssue = kavitaIssue(id: "chapter-2", title: "Akira 002", seriesKey: "series-7")
    let seriesItem = try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "kavita:library:k-comics::series-7", issues: [firstIssue, secondIssue])

    let actionAvailability = buildRemoteDownloadActionAvailability(
      sourceItems: [seriesItem, firstIssue, secondIssue], allItems: [firstIssue, secondIssue],
      downloadedItemIds: ModelStringSet(), downloadingItemIds: ModelStringSet([seriesItem.id]))

    #expect(actionAvailability.activeDownloadingItemIds.contains(seriesItem.id))
    #expect(actionAvailability.activeDownloadingItemIds.contains(firstIssue.id))
    #expect(actionAvailability.activeDownloadingItemIds.contains(secondIssue.id))
    #expect(!actionAvailability.downloadableItemIds.contains(firstIssue.id))
    #expect(!actionAvailability.downloadableItemIds.contains(secondIssue.id))
  }

  @Test("series containers do not expose read status toggle") func test12() throws {
    let seriesItem = try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "kavita:library:k-comics::series-7",
      issues: [kavitaIssue(id: "chapter-1", title: "Akira 001", seriesKey: "series-7")])

    libraryAssertNil(libraryBookReadAction(item: seriesItem, progress: nil))
  }
}

private func kavitaIssue(
  id: String,
  title: String,
  seriesKey: String
) -> ReadableItem {
  return ReadableItem(
    id: "kavita:item:\(id)", sourceType: SourceType.KAVITA, libraryId: "kavita:library:k-comics",
    remoteId: id, remoteFileType: seriesKey, title: title, format: FormatType.CBZ,
    comicMetadata: ComicMetadata(series: "Akira", issueTitle: title))
}

private func stumpIssue(
  id: String,
  title: String,
  seriesKey: String,
  seriesCoverUrl: String? = nil
) -> ReadableItem {
  return ReadableItem(
    id: "stump:item:\(id)", sourceType: SourceType.STUMP, libraryId: "stump:library:stump-comics",
    remoteId: id, remoteFileType: seriesKey, title: title, format: FormatType.CBZ,
    seriesCoverUrl: seriesCoverUrl, comicMetadata: ComicMetadata(series: "Akira", issueTitle: title)
  )
}
