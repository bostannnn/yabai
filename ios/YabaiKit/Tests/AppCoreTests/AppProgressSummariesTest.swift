import AppCore
import CoreModel
import FeatureLibrary
import FeatureReaderCore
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
