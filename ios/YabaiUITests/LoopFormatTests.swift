#if targetEnvironment(simulator)
import UIKit
import XCTest

// Run after the library setup tests, with the offline fixtures in the local Files root.
extension LoopAcceptanceTests {
  @MainActor func test8BrokenArchive() {
    launch()
    chooseFixture("Damaged")
    XCTAssertTrue(element("Choose file").waitForExistence(timeout: 25))
    attachScreen("broken")
    open("Choose file")
    XCTAssertTrue(button("Cancel").waitForExistence(timeout: 20))
    button("Cancel").tap()
    XCTAssertTrue(element("More options").waitForExistence(timeout: 15))
    XCTAssertFalse(element("Choose file").exists)
  }

  @MainActor func test8ComicCBZ() { checkArchive("Tidal Atlas", tag: "cbz") }
  @MainActor func test8ComicCBR() { checkArchive("Moon Atlas", tag: "cbr") }

  @MainActor private func checkArchive(_ title: String, tag: String) {
    launch()
    chooseFixture(title)
    let pages = element("Pages")
    guard pages.waitForExistence(timeout: 35) else {
      attachScreen(tag + "-opening")
      return XCTFail("The archive did not reach the comics reader")
    }
    XCTAssertTrue(readingPosition(1).waitForExistence(timeout: 12))
    XCTAssertTrue(element("Added to Local").waitForNonExistence(timeout: 15))
    attachScreen(tag)
    pages.tap()
    let second = element("Go to page 2")
    guard second.waitForExistence(timeout: 12) else {
      attachScreen(tag + "-missing-pages")
      return XCTFail("No second page in the comic page picker")
    }
    attachScreen(tag + "-pages")
    XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == 'Close'")).count, 1)
    second.tap()
    XCTAssertTrue(readingPosition(2).waitForExistence(timeout: 12))
    attachScreen(tag + "-second")
    open("Back to library")
    XCTAssertTrue(element("More options").waitForExistence(timeout: 15))
  }

  // The web accessibility tree can publish the title before the first frame paints.
  // Island Hours has text in this region, below the toolbar, on either paper.
  @MainActor private func assertFirstChapterRendered() {
    let height = app.frame.height
    for _ in 0..<12 {
      if let image = XCUIScreen.main.screenshot().image.cgImage {
        let scale = CGFloat(image.height) / height
        let band = CGRect(x: 0, y: 126 * scale, width: CGFloat(image.width), height: 160 * scale)
        if let page = image.cropping(to: band),
           let sample = CGContext(data: nil, width: 360, height: 160, bitsPerComponent: 8,
             bytesPerRow: 360, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0) {
          sample.draw(page, in: CGRect(x: 0, y: 0, width: 360, height: 160))
          if let bytes = sample.data?.assumingMemoryBound(to: UInt8.self) {
            let pixels = UnsafeBufferPointer(start: bytes, count: 360 * 160)
            let background = Int(pixels[0])
            if pixels.lazy.filter({ abs(Int($0) - background) > 65 }).prefix(100).count == 100 {
              return
            }
          }
        }
      }
      RunLoop.current.run(until: Date().addingTimeInterval(0.5))
    }
    attachScreen("missing-chapter")
    XCTFail("No visible chapter text below the reader controls")
  }

  @MainActor func test8ReflowableBook() {
    launch()
    chooseFixture("Island Hours")
    let contents = element("Table of contents")
    guard contents.waitForExistence(timeout: 40) else {
      attachScreen("epub-opening")
      return XCTFail("The EPUB did not reach the text reader")
    }
    XCTAssertTrue(element("Early ferry").waitForExistence(timeout: 20))
    XCTAssertTrue(element("Added to Local").waitForNonExistence(timeout: 15))
    XCTAssertTrue(element("Finding your page…").waitForNonExistence(timeout: 15))
    assertFirstChapterRendered()
    attachScreen("epub")
    contents.tap()
    XCTAssertTrue(element("Late crossing").waitForExistence(timeout: 10))
    attachScreen("epub-contents")
    XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == 'Close'")).count, 1)
    open("Late crossing")
    XCTAssertTrue(element("Contents").waitForNonExistence(timeout: 12))
    XCTAssertTrue(element("Late crossing").waitForExistence(timeout: 15))
    attachScreen("epub-last")
    open("Back to library")
    XCTAssertTrue(element("More options").waitForExistence(timeout: 15))
  }
}
#endif
