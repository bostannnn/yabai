import FeatureReaderCore
import SwiftUI
import Testing
import YabaiUI

@MainActor struct ReaderPanelHeaderAddedTests {
  @Test("Added: a reader's only header stays above tall rows in portrait and landscape")
  func readerHeader() throws {
    let tag = "epub-preferences-sheet"
    let header = AppPanelHeader("Font", onBack: {}, onClose: {}, closeIdentifier: tag + "-close")
    for size in [CGSize(width: 393, height: 852), CGSize(width: 852, height: 393)] {
      let panel = ReaderPanel(
        visible: true, placement: .end, width: 360,
        slot: .init(sheetMaxHeight: 596, topBarInset: 64, windowHeight: size.height),
        onDismissRequest: {}, testTag: tag
      ) {
        header
        ScrollView { Color.clear.frame(height: 1200) }.frame(idealHeight: 1200)
      }.environment(\.readerGlassEnabled, false)
      // The first row directly under the 13 pt handle, or directly below the landscape bar.
      let origin = size.width < size.height ? CGPoint(x: 0, y: 269) : CGPoint(x: 492, y: 64)
      try checkHeader(panel.frame(width: size.width, height: size.height), at: origin,
                      against: header.environment(\.loopSheet, true).frame(width: size.width - origin.x, height: 128, alignment: .top)
                        .foregroundStyle(EnvironmentValues().loopColors.onBackground).background(EnvironmentValues().loopColors.raised))
    }
  }

  @Test("Added: a titled floating panel supplies its own header, subtitle, Back and Close")
  func kitHeader() throws {
    let panel = AppFloatingPanel(
      visible: true, title: "Contents", subtitle: "44 chapters", onBack: {},
      onDismissRequest: {}, topBarInset: 64, testTag: "contents"
    ) { Color.clear.frame(height: 120) }
    let header = AppPanelHeader("Contents", subtitle: "44 chapters", onBack: {}, onClose: {})
    try checkHeader(panel.frame(width: 852, height: 393), at: CGPoint(x: 492, y: 64),
                    against: header.environment(\.loopSheet, true).frame(width: 360, height: 128, alignment: .top)
                      .foregroundStyle(EnvironmentValues().loopColors.onBackground).background(EnvironmentValues().loopColors.raised))
  }

  private func checkHeader(_ panel: some View, at origin: CGPoint, against header: some View) throws {
    let image = try #require(ImageRenderer(content: panel).cgImage)
    let reference = try #require(ImageRenderer(content: header).cgImage)
    // Two rows of pixels must match one header followed by blank space. Skip corners and hairline.
    let rect = CGRect(x: 12, y: 14, width: reference.width - 24, height: reference.height - 18)
    func pixels(_ image: CGImage, _ rect: CGRect) throws -> Data {
      let crop = try #require(image.cropping(to: rect))
      let context = try #require(CGContext(data: nil, width: crop.width, height: crop.height, bitsPerComponent: 8,
        bytesPerRow: crop.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
      context.draw(crop, in: CGRect(origin: .zero, size: rect.size))
      return Data(bytes: try #require(context.data), count: context.bytesPerRow * crop.height)
    }
    let actual = try pixels(image, rect.offsetBy(dx: origin.x, dy: origin.y))
    let expected = try pixels(reference, rect)
    #expect(actual.count == expected.count)
    // The clipped, shadowed surface composites antialiased glyphs in a separate
    // pass. Keep the 8-bit channel tolerance tight and check the whole band.
    let errors = zip(actual, expected).map { abs(Int($0) - Int($1)) }
    #expect(errors.allSatisfy { $0 <= 3 })
    #expect(errors.reduce(0, +) < actual.count / 10)
  }
}
