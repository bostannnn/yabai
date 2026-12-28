import CoreModel
import Foundation
import Testing

@testable import YabaiApp

@MainActor struct DownloadItemIndexTests {
  @Test func historyReceivesFileIdsAndTheDownloadAction() throws {
    // DownloadsSheet disables its missing-file row unless the host supplies both inputs.
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
    let host = try String(contentsOf: root.appendingPathComponent("Sources/YabaiApp/DownloadsHost.swift"),
                          encoding: .utf8)
    #expect(host.contains("downloadedItemIds: route.ui.downloadedRemoteItemIds"))
    #expect(host.contains("onDownload: owner.onDownloadRemoteItems"))
  }

  @Test func oneCatalogPassPerRevision() {
    let index = DownloadItemIndex()
    var reads = 0
    let items = (0..<5_000).lazy.map { number in
      reads += 1
      return ReadableItem(id: String(number), sourceType: .KAVITA, libraryId: "books",
                          title: "Book \(number)", format: .EPUB)
    }
    for _ in 0..<100 {
      #expect(index.item("4999", in: items, revision: 1)?.title == "Book 4999")
      #expect(index.item("missing", in: items, revision: 1) == nil)
    }
    #expect(reads == 5_000 + 100)
    let reversed = (0..<5_000).lazy.map { items[4_999 - $0] }
    #expect(index.item("4999", in: reversed, revision: 2)?.title == "Book 4999")
    #expect(reads == 10_000 + 101)
  }

  @Test func firstDuplicateWinsAndIdsAreLiteral() {
    let items = ["é", "e\u{301}", "é"].enumerated().map { n, id in
      ReadableItem(id: id, sourceType: .KAVITA, libraryId: "books", title: String(n), format: .EPUB)
    }
    let index = DownloadItemIndex()
    #expect(index.item("é", in: items, revision: 0)?.title == "0")
    #expect(index.item("e\u{301}", in: items, revision: 0)?.title == "1")
  }
}
