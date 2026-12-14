import CoreModel
import FeatureReaderCore
import Testing

@testable import AppKavita

struct KavitaEpubProgressTest {
  @Test("epub push sends the saved chapter index instead of the readium position")
  func epubPushSendsTheSavedChapterIndexInsteadOfTheReadiumPosition() {
    let snapshot = ReaderProgressSnapshot(
      itemId: epubItem.id,
      locatorType: LocatorType.CFI,
      page: 145,
      cfi: savedLocator(readingOrderIndex: 4),
      percent: 0.31
    )

    #expect(snapshot.kavitaPageNum(item: epubItem) == 4)
  }

  @Test("older epub saves estimate the chapter from the book percent")
  func olderEpubSavesEstimateTheChapterFromTheBookPercent() {
    let snapshot = ReaderProgressSnapshot(
      itemId: epubItem.id,
      locatorType: LocatorType.CFI,
      page: 145,
      cfi: savedLocator(readingOrderIndex: nil),
      percent: 0.31
    )

    #expect(snapshot.kavitaPageNum(item: epubItem) == 9)
  }

  @Test("a chapter position pulled from Kavita is pushed back unchanged")
  func aChapterPositionPulledFromKavitaIsPushedBackUnchanged() {
    let snapshot = ReaderProgressSnapshot(
      itemId: epubItem.id,
      locatorType: LocatorType.PAGE,
      page: 6,
      percent: 0.2
    )

    #expect(snapshot.kavitaPageNum(item: epubItem) == 6)
  }

  @Test("comic push keeps the page index")
  func comicPushKeepsThePageIndex() {
    let comic = epubItem.copy {
      $0.format = FormatType.CBZ
      $0.pageCount = 24
    }
    let snapshot = ReaderProgressSnapshot(
      itemId: comic.id,
      locatorType: LocatorType.PAGE,
      page: 12
    )

    #expect(snapshot.kavitaPageNum(item: comic) == 12)
  }

  @Test("remote position in the local chapter keeps the exact local spot")
  func remotePositionInTheLocalChapterKeepsTheExactLocalSpot() {
    let local = localEpubProgress(readingOrderIndex: 4)

    #expect(kavitaLocalRefinesRemote(local: local, remote: remoteChapter(4)))
    #expect(!kavitaLocalRefinesRemote(local: local, remote: remoteChapter(5)))
    #expect(
      !kavitaLocalRefinesRemote(
        local: local, remote: remoteChapter(4).copy { $0.isFinished = true }))
  }

  @Test("remote unread keeps a local position only in the first chapter")
  func remoteUnreadKeepsALocalPositionOnlyInTheFirstChapter() {
    #expect(kavitaLocalRefinesRemote(local: localEpubProgress(readingOrderIndex: 0), remote: nil))
    #expect(!kavitaLocalRefinesRemote(local: localEpubProgress(readingOrderIndex: 2), remote: nil))
  }

  @Test("comics and older epub saves never override remote progress")
  func comicsAndOlderEpubSavesNeverOverrideRemoteProgress() {
    let comic = ProgressSyncSnapshot(
      itemId: epubItem.id,
      locatorType: LocatorType.PAGE,
      page: 4,
      syncState: SyncState.CLEAN
    )

    #expect(!kavitaLocalRefinesRemote(local: comic, remote: remoteChapter(4)))
    #expect(
      !kavitaLocalRefinesRemote(
        local: localEpubProgress(readingOrderIndex: nil), remote: remoteChapter(0)))
  }

  @Test("remote unread keeps a comic open on its first page")
  func remoteUnreadKeepsAComicOpenOnItsFirstPage() {
    let comic = ProgressSyncSnapshot(
      itemId: epubItem.id,
      locatorType: LocatorType.PAGE,
      page: 0,
      syncState: SyncState.CLEAN
    )

    #expect(kavitaLocalRefinesRemote(local: comic, remote: nil))
    #expect(!kavitaLocalRefinesRemote(local: comic.copy { $0.page = 3 }, remote: nil))
    #expect(!kavitaLocalRefinesRemote(local: comic.copy { $0.isFinished = true }, remote: nil))
    #expect(
      !kavitaLocalRefinesRemote(local: comic.copy { $0.isExplicitUnreadReset = true }, remote: nil))
  }
}

private let epubItem = ReadableItem(
  id: "kavita:item:42", sourceType: .KAVITA, libraryId: "kavita:library:5", remoteId: "42",
  remoteFileId: "7", remoteFileType: "12", title: "Novel", format: .EPUB, pageCount: 30)

private func localEpubProgress(readingOrderIndex: Int?) -> ProgressSyncSnapshot {
  ProgressSyncSnapshot(
    itemId: epubItem.id, locatorType: .CFI, page: 145,
    cfi: savedLocator(readingOrderIndex: readingOrderIndex),
    percent: 0.31, syncState: .CLEAN, updatedAtEpochMillis: 10)
}

private func remoteChapter(_ index: Int) -> ReadingProgress {
  ReadingProgress(
    itemId: epubItem.id, locatorType: .PAGE, page: index, percent: Double(index) / 30,
    updatedAtEpochMillis: 20)
}

private func savedLocator(readingOrderIndex: Int?) -> String {
  let index = readingOrderIndex.map { ",\"readingOrderIndex\":\($0)" } ?? ""
  return
    #"{"href":"/chapter-5.xhtml","type":"application/xhtml+xml","locations":{"progression":0.4,"position":145,"totalProgression":0.31\#(index)}}"#
}
