import Foundation
import Testing

@testable import CoreModel

struct ReadableFormatSupportTest {

  @Test("readable format classification includes all active readers")
  func case1() throws {
    #expect(FormatType.EPUB.isBookReaderFormat())
    #expect(FormatType.PDF.isBookReaderFormat())
    #expect(FormatType.CBZ.isComicReaderFormat())
    #expect(FormatType.CBR.isComicReaderFormat())
    #expect(AppReadableFormats == [.EPUB, .PDF, .CBZ, .CBR])
  }
  @Test("readable format resolves from type extension or file name")
  func case2() throws {
    #expect(readableFormatFromTypeOrExtension(type: "EPUB", extension: "pdf") == .EPUB)
    for (ext, format) in [
      ("pdf", FormatType.PDF), ("cbz", .CBZ), ("zip", .CBZ), ("cbr", .CBR), ("rar", .CBR),
    ] {
      #expect(readableFormatFromTypeOrExtension(type: nil, extension: ext) == format)
    }
    #expect(
      readableFormatFromTypeOrExtension(type: nil, extension: nil, fileName: "Issue.cbz") == .CBZ)
    #expect(
      readableFormatFromTypeOrExtension(type: "mobi", extension: nil, fileName: "book.mobi") == nil)
  }
}
