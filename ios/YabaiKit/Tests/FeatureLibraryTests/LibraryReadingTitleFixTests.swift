import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LibraryReadingTitleFixTests {
  @Test func fix_reading_title_measures_full_text_before_truncating() throws {
    let title = "Harry Potter and the Goblet of Fire"
    let tooLarge = Text(title).appTextStyle(AppBookType.title(
      DesignTokens.Typography.panelTitle.adjusted(size: 26, lineHeight: 29.9, weight: 500), comic: false))
      .fixedSize(horizontal: false, vertical: true).frame(width: 197)
    #expect(try #require(ImageRenderer(content: tooLarge).cgImage).height > 60)
    let expected = Text(title).appTextStyle(
      AppBookType.title(DesignTokens.Typography.panelTitle.adjusted(size: 24, lineHeight: CGFloat(24) * 1.15, weight: 500), comic: false)
    ).fixedSize(horizontal: false, vertical: true)
    let reference = ImageRenderer(content: expected.frame(width: 197))
    #expect(try #require(reference.cgImage).height <= 56)
    let actual = try screenPixels(
      LibraryReadingCardTitle(title: title, comic: false)
        .frame(width: 197, height: 60, alignment: .topLeading))
    let expectedPixels = try screenPixels(expected.frame(width: 197, height: 60, alignment: .topLeading))
    let difference = screenPixelDifference(actual, expectedPixels)
    #expect(difference <= 1)
  }
  @Test func fix_reading_title_preserves_tall_steps_and_smallest_ellipsis() throws {
    for (title, tall, size, lines) in [
      ("Dune", false, 26, 2),
      ("Dune", true, 28, 4),
      (String(repeating: "Harry Potter and the Goblet of Fire ", count: 6), false, 20, 2),
      (String(repeating: "Harry Potter and the Goblet of Fire ", count: 6), true, 22, 4)
    ] {
      let style = AppBookType.title(DesignTokens.Typography.panelTitle.adjusted(
        size: CGFloat(size), lineHeight: CGFloat(size) * 1.15, weight: 500), comic: false)
      let actual = try screenPixels(LibraryReadingCardTitle(title: title, comic: false, tall: tall)
        .frame(width: 197, height: 140, alignment: .topLeading))
      let reference = try screenPixels(Text(title).appTextStyle(style).lineLimit(lines)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 197, height: 140, alignment: .topLeading))
      #expect(screenPixelDifference(actual, reference) <= 1)
    }
  }

}
