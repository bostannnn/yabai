import CoreModel
import DataGrimmory
import FeatureReaderCore
import Testing

@testable import AppGrimmory

struct GrimmoryEpubProgressUploadTest {
  private let item = ReadableItem(
    id: SourceType.GRIMMORY.remoteItemId("epub-book"), sourceType: .GRIMMORY,
    libraryId: SourceType.GRIMMORY.remoteLibraryId("books"), remoteId: "epub-book",
    remoteFileId: "epub-book-file", remoteFileType: "EPUB", title: "Девица Кристина", format: .EPUB)
  private func epubSnapshot(_ cfi: String) -> ReaderProgressSnapshot {
    .init(
      itemId: item.id, locatorType: .CFI, cfi: cfi, percent: 0.39, syncState: .DIRTY,
      updatedAtEpochMillis: 20)
  }

  @Test("sends the CFI even when the chapter anchor comes first")
  func sendsTheCFIEvenWhenTheChapterAnchorComesFirst() throws {
    let locator =
      #"{"href":"OEBPS/text/part03.xhtml","type":"application/xhtml+xml","locations":{"fragments":["ch3","epubcfi(/6/12!/4/2[ch3]/120/1:0)"],"totalProgression":0.39}}"#
    let update = try #require(epubSnapshot(locator).toGrimmoryProgressUpdate(item: item))
    #expect(update.positionData == "epubcfi(/6/12!/4/2[ch3]/120/1:0)")
    #expect(update.positionHref == "OEBPS/text/part03.xhtml")
  }

  @Test("sends the chapter and its progress instead of the reader locator when there is no CFI")
  func sendsTheChapterAndItsProgressInsteadOfTheReaderLocatorWhenThereIsNoCFI() throws {
    let locator =
      #"{"href":"OEBPS\/Text\/%D0%93%D0%BB%D0%B0%D0%B2%D0%B0%206.xhtml","type":"application\/xhtml+xml","locations":{"readingOrderIndex":8,"progression":0.4,"position":99,"totalProgression":0.4689}}"#
    let update = try #require(epubSnapshot(locator).toGrimmoryProgressUpdate(item: item))
    #expect(update.positionData == nil)
    #expect(update.positionHref == "OEBPS/Text/Глава 6.xhtml")
    let chapter = try #require(update.contentSourceProgressPercent)
    #expect(abs(chapter - 40) <= 0.0001)
    #expect(abs(update.percent - 0.39) <= 0.0001)
  }

  @Test("sends a bare CFI as it is and drops anything else")
  func sendsABareCFIAsItIsAndDropsAnythingElse() throws {
    let cfi = try #require(
      epubSnapshot("epubcfi(/6/14!/4/2/10)").toGrimmoryProgressUpdate(item: item))
    let other = try #require(epubSnapshot("chapter-2").toGrimmoryProgressUpdate(item: item))
    #expect(cfi.positionData == "epubcfi(/6/14!/4/2/10)")
    #expect(other.positionData == nil)
    #expect(abs(other.percent - 0.39) <= 0.0001)
  }

  @Test("sends only the percent for an EPUB without a locator")
  func sendsOnlyThePercentForAnEPUBWithoutALocator() throws {
    let snapshot = ReaderProgressSnapshot(
      itemId: item.id, locatorType: .PERCENT, percent: 0.55, syncState: .DIRTY,
      updatedAtEpochMillis: 20)
    let update = try #require(snapshot.toGrimmoryProgressUpdate(item: item))
    #expect(update.positionData == nil)
    #expect(update.positionHref == nil)
    #expect(abs(update.percent - 0.55) <= 0.0001)
  }

  @Test func addedAnchorIsRemovedBeforeDecodingAndBooleanIsNotProgress() throws {
    let locator = #"{"href":"book+name%23part.xhtml#anchor","locations":{"progression":true}}"#
    let update = try #require(epubSnapshot(locator).toGrimmoryProgressUpdate(item: item))
    #expect(update.positionHref == "book+name#part.xhtml")
    #expect(update.contentSourceProgressPercent == nil)
    let damaged = epubSnapshot(#"{"href":"book%FF.xhtml","locations":{"progression":"0.25"}}"#)
    let recovered = try #require(damaged.toGrimmoryProgressUpdate(item: item))
    #expect(recovered.positionHref == "book�.xhtml")
    #expect(recovered.contentSourceProgressPercent == 25)
  }
}
