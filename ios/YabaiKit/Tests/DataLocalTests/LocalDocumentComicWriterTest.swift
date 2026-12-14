import CoreModel
import Testing
import Foundation
@testable import DataLocal

struct LocalDocumentComicWriterTest {
  @Test("comic info writer is parsed") func parsed() {
    let metadata = parseComicInfoMetadata(Data("<?xml version=\"1.0\"?><ComicInfo><Series>Look Back</Series><Writer>Tatsuki Fujimoto, Somebody Else</Writer></ComicInfo>".utf8))
    #expect(metadata?.writer == "Tatsuki Fujimoto, Somebody Else")
  }
  @Test("comic archive writers become comic writers, not a book author") func comicWriters() {
    let item = recordToReadableItem(sampleRecord(author: "Tatsuki Fujimoto, Somebody Else"))
    #expect(item.comicMetadata?.writers == ["Tatsuki Fujimoto", "Somebody Else"]); #expect(item.bookMetadata == nil)
  }
  @Test("epub author stays a book author") func epubAuthor() {
    let item = recordToReadableItem(sampleRecord(format: .EPUB, author: "Donna Tartt"))
    #expect(item.bookMetadata?.author == "Donna Tartt"); #expect(item.comicMetadata == nil)
  }
  @Test("comic without author or issue details has no comic metadata") func noMetadata() {
    let item = recordToReadableItem(sampleRecord(format: .CBR))
    #expect(item.comicMetadata == nil); #expect(item.bookMetadata == nil)
  }
  @Test("comic archive title strips cbz and cbr suffixes case insensitively") func title() {
    #expect("Akira v01.cbz".comicArchiveTitle() == "Akira v01")
    #expect("Blame! v02.CBR".comicArchiveTitle() == "Blame! v02")
    #expect("Planetes".comicArchiveTitle() == "Planetes")
  }
}
