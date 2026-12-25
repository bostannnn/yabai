import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LibraryReadingTitleFixTests {
  @Test func fix_reading_title_measures_full_text_before_truncating() throws {
    let title = "Harry Potter and the Goblet of Fire"
    // Find a width at which the installed serif needs the second step.
    func candidate(_ size: CGFloat) -> some View {
      Text(title).appTextStyle(AppBookType.title(title, style:
        DesignTokens.Typography.panelTitle.adjusted(size: size, lineHeight: size * 1.15)))
        .fixedSize(horizontal: false, vertical: true)
    }
    func height(_ size: CGFloat, _ width: CGFloat) throws -> Int {
      try #require(ImageRenderer(content: candidate(size).frame(width: width)).cgImage).height
    }
    let width = try #require(try stride(from: CGFloat(220), through: 140, by: -2).first { width in
      try height(26, width) > 60 && height(24, width) <= 56
    })
    let expected = candidate(24)
    let actual = try screenPixels(
      LibraryReadingCardTitle(title: title, comic: false)
        .frame(width: width, height: 60, alignment: .topLeading))
    let expectedPixels = try screenPixels(expected.frame(width: width, alignment: .leading).clipped().frame(height: 60, alignment: .topLeading))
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
      let reference = try screenPixels(Text(title).appTextStyle(style).lineLimit(lines).truncationMode(.tail)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 197, alignment: .leading).clipped()
        .frame(width: 197, height: 140, alignment: .topLeading))
      #expect(screenPixelDifference(actual, reference) <= 1, "Size \(size), lines \(lines)")
    }
  }

}
