import AppCore
import CoreModel
import FeatureLibrary
import FeatureReaderCore
@testable import FeatureLists
import Testing

struct AppProgressSummariesTest {
  private let starts: [Float] = [0, 0.1, 0.24, 0.38, 0.61, 0.8]
  private func summary(_ finished: Bool) throws -> ItemProgressSummary {
    let book = ReadableItem(
      id: "local:book", sourceType: .LOCAL, libraryId: "local", title: "The Salt Orchard",
      format: .EPUB)
    let summaries = try buildProgressSummaries(
      items: [book],
      progressByItemId: [
        book.id: .init(
          itemId: book.id, locatorType: .CFI, page: 47, percent: 0.64, isFinished: finished)
      ],
      sessionByItemId: [
        book.id: .init(
          itemId: book.id, pageCount: 73,
          preferences: readerSessionChapterPreferences(
            position: .init(index: 3, count: 6, title: "Low Tide", starts: starts)))
      ], localPageCountProvider: { _ in 0 })
    return try #require(summaries[book.id])
  }
  @Test("an EPUB summary carries the chapter its reader saved")
  func anEPUBSummaryCarriesTheChapterItsReaderSaved() throws {
    let value = try summary(false)
    #expect(value.chapter == 3)
    #expect(value.chapterCount == 6)
    #expect(value.chapterTitle == "Low Tide")
    #expect(value.chapterStarts == starts)
  }
  @Test("a finished book drops the chapter but keeps how many it has and where they start")
  func aFinishedBookDropsTheChapterButKeepsHowManyItHasAndWhereTheyStart() throws {
    let value = try summary(true)
    #expect(value.chapter == nil)
    #expect(value.chapterTitle == nil)
    #expect(value.chapterCount == 6)
    #expect(value.chapterStarts == starts)
  }
}

extension AppProgressSummariesTest {
  private func lastPage(_ item: ReadableItem, finished: Bool = false, percent: Double? = nil,
                        type: LocatorType = .PAGE) throws -> ItemProgressSummary {
    let saved = ReaderProgressSnapshot(itemId: item.id, locatorType: type, page: type == .PAGE ? 9 : nil,
                                       percent: percent, isFinished: finished)
    let summaries = try buildProgressSummaries(items: [item], progressByItemId: [item.id: saved],
                                               sessionByItemId: [:], localPageCountProvider: { _ in 0 })
    return try #require(summaries[item.id])
  }

  @Test(arguments: [FormatType.CBZ, .CBR])
  func theOpenLastPageOfAComicIsInProgressUntilFinished(format: FormatType) throws {
    let comic = persistenceItem(source: .LOCAL, format: format)
    let open = try lastPage(comic, percent: 1)
    #expect(Optional(open).readingStatus() == .IN_PROGRESS)
    #expect(open.currentPage == 10)
    #expect(try open.tileLabel == "99%")
    #expect(try Optional(lastPage(comic, finished: true)).readingStatus() == .FINISHED)
  }

  @Test func aServerComicCanFinishByPercentageWithOrWithoutAPage() throws {
    let comic = persistenceItem(source: .GRIMMORY)
    #expect(try Optional(lastPage(comic)).readingStatus() == .IN_PROGRESS)
    for locator in [LocatorType.PAGE, .PERCENT, .CFI] {
      #expect(try lastPage(comic, percent: 1, type: locator).isFinished)
      #expect(try !lastPage(comic, percent: 0.999, type: locator).isFinished)
      #expect(try !lastPage(comic, percent: 1.01, type: locator).isFinished)
    }
    for format in [FormatType.PDF, .EPUB] {
      let other = persistenceItem(format: format, kind: .BOOK)
      let value = try lastPage(other, percent: 1)
      #expect(value.fraction == 1 && !value.isFinished)
    }
  }

  @MainActor @Test(arguments: [false, true])
  func thePileAndUnreadDownloadsKeepTheUnfinishedIssueUntilFinish(done: Bool) throws {
    let first = listIssue(1).copy { $0.pageCount = 10 }
    let second = listIssue(2)
    let issues = [first, second]
    let progress: ModelStringMap<ItemProgressSummary> = [first.id: try lastPage(first, finished: done)]
    let items = ModelStringMap(issues.map { ($0.id, $0) })
    let list = UserList(id: "club", name: "Club", description: nil, kind: .User, order: .Custom,
                        hideFinished: true, createdAtEpochMillis: 1, updatedAtEpochMillis: 1, lastOpenedAtEpochMillis: 0,
                        entries: issues.enumerated().map { $0.element.toUserListEntry(position: $0.offset, addedAtEpochMillis: 1) })
    let next = done ? second : first
    #expect(librarySeriesNextIssue(issues: issues, progressByItemId: progress)?.item == next)
    #expect(list.books(items, progress).nextToRead()?.item == next)
    let pile = listPagePile(name: list.name, books: list.books(items, progress))
    #expect(pile.books.first?.item == next)
    #expect(try list.nextToKeepDownloaded(items, progress) == (done ? [second] : issues))
    #expect(list.tileCaption(progress) == (done ? "1 of 2 read" : "2 books"))
    let single = list.copy { $0.entries.removeLast() }
    let catalog = ListsCatalog(own: [single], server: [], preferences: [:], showing: .init(), progressByItemId: progress)
    #expect(catalog.isFinished(single) == done)
    let page = try UserListPageState(list: list, books: list.books(items, progress),
      onOpenBook: { _ in }, onEdit: {}, onFilters: { _ in })
    #expect(page.shown.compactMap(\.book.item) == (done ? [second] : issues))
    try page.setNarrowing(.init(readingStatuses: [.IN_PROGRESS]))
    #expect(page.filtersCount == 1)
    #expect(page.shown.compactMap(\.book.item) == (done ? [] : [first]))
  }
}
