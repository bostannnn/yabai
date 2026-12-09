import CoreModel
import Testing

@testable import FeatureReaderCore

struct ReaderChapterPositionTest {
  @Test("chapter position round trips through the session preferences") func roundTrip() {
    let position = ReaderChapterPosition(
      index: 3, count: 4, title: "The Meridian Line", starts: [0, 0.1, 0.24, 0.6125])
    let session = ReaderSessionSnapshot(
      itemId: "book", preferences: readerSessionChapterPreferences(position: position))
    #expect(session.chapterPosition == position)
  }
  @Test("a position saved before titles and starts reads without them") func legacy() {
    let session = ReaderSessionSnapshot(
      itemId: "book", preferences: [ReaderSessionChapterKey: "3/6"])
    #expect(session.chapterPosition == ReaderChapterPosition(index: 3, count: 6))
  }
  @Test("starts that don't match the chapters or don't rise are left out") func startsValidation() {
    func startsOf(_ value: String) -> [Float]? {
      ReaderSessionSnapshot(
        itemId: "book",
        preferences: [ReaderSessionChapterKey: "1/3", ReaderSessionChapterStartsKey: value]
      ).chapterPosition?.starts
    }
    #expect(startsOf("0.0000,0.5000") == [])
    #expect(startsOf("0.0000,0.6000,0.5000") == [])
    #expect(startsOf("0.0000,0.2000,0.7000") == [0, 0.2, 0.7])
  }
  @Test("an unknown or malformed chapter reads as none") func malformed() {
    #expect(
      ReaderSessionSnapshot(
        itemId: "book", preferences: readerSessionChapterPreferences(position: nil)
      ).chapterPosition == nil)
    #expect(ReaderSessionSnapshot(itemId: "book").chapterPosition == nil)
    #expect(
      ReaderSessionSnapshot(itemId: "book", preferences: [ReaderSessionChapterKey: "7/6"])
        .chapterPosition == nil)
    #expect(
      ReaderSessionSnapshot(itemId: "book", preferences: [ReaderSessionChapterKey: "two/six"])
        .chapterPosition == nil)
  }
  @Test func halfUpFormattingOfThePromotedFloat() {
    let position = ReaderChapterPosition(index: 1, count: 4, starts: [0, 0.125, 1 / 3, 0.99995])
    #expect(
      readerSessionChapterPreferences(position: position)[ReaderSessionChapterStartsKey]
        == "0.0000,0.1250,0.3333,0.9999")
    #expect(readerFourDecimals(-0.99995) == "-0.9999")
    #expect(readerFourDecimals(-0.0) == "-0.0000")
    #expect(readerFourDecimals(0.00005) == "0.0000")
    #expect(readerFourDecimals(0.12345) == "0.1235")
    #expect(readerFourDecimals(0.6125) == "0.6125")
  }
  @Test func chapterParsingKeepsKotlinQuirks() {
    let session = ReaderSessionSnapshot(
      itemId: "book",
      preferences: [
        ReaderSessionChapterKey: "+1/2", ReaderSessionChapterTitleKey: " Title ",
        ReaderSessionChapterStartsKey: "oops, -0.5f,1.25",
      ])
    #expect(
      session.chapterPosition
        == ReaderChapterPosition(index: 1, count: 2, title: " Title ", starts: [-0.5, 1.25]))
    #expect(
      ReaderSessionSnapshot(itemId: "book", preferences: [ReaderSessionChapterKey: "1/2/"])
        .chapterPosition == nil)
  }
}
