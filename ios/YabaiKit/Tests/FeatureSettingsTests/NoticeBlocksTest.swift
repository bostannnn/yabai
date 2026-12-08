import CoreModel
import Foundation
import Testing

@testable import FeatureSettings

struct NoticeBlocksTest {
  @Test("headings rules and reflowed paragraphs come out in order")
  func test1() {
    let blocks = parseNoticeBlocks(
      """
      # Third-party notices

      ## Manrope (UI typeface)

      Bundled as `manrope.ttf`.
      Licensed under the OFL.

      ---

      ---

      PREAMBLE
      The goals.
      """)
    #expect(
      blocks == [
        .heading("Manrope (UI typeface)"),
        .paragraph("Bundled as 'manrope.ttf'. Licensed under the OFL."), .rule,
        .paragraph("PREAMBLE The goals."),
      ])
  }
}
