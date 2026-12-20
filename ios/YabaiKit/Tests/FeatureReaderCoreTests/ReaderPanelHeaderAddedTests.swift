import FeatureReaderCore
import SwiftUI
import Testing
@testable import YabaiUI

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
      let portrait = size.width < size.height
      let origin = portrait ? CGPoint(x: 0, y: 269) : CGPoint(x: 492, y: 64)
      try checkHeader(panel.frame(width: size.width, height: size.height), in: size, at: origin,
                      handle: portrait ? 13 : 0, against: header)
    }
  }

  @Test("Added: a titled floating panel supplies its own header, subtitle, Back and Close")
  func kitHeader() throws {
    let panel = AppFloatingPanel(
      visible: true, title: "Contents", subtitle: "44 chapters", onBack: {},
      onDismissRequest: {}, topBarInset: 64, testTag: "contents"
    ) { Color.clear.frame(height: 120) }
    let header = AppPanelHeader("Contents", subtitle: "44 chapters", onBack: {}, onClose: {})
    let size = CGSize(width: 852, height: 393)
    try checkHeader(panel.frame(width: size.width, height: size.height), in: size,
                    at: CGPoint(x: 492, y: 64), handle: 0, against: header)
  }

  private func checkHeader(_ panel: some View, in size: CGSize, at origin: CGPoint,
                           handle: CGFloat, against header: some View) throws {
    let image = try #require(ImageRenderer(content: panel).cgImage)
    // Render the independent header on the same full-height gradient. The
    // portrait handle occupies the first 13 points of the sheet.
    let width = size.width - origin.x
    let depth = LoopSurfaceDepth(colors: EnvironmentValues().loopColors, oled: false,
                                 increasedContrast: false, readerPhone: handle > 0)
    let referenceView = header.environment(\.loopSheet, true)
      .foregroundStyle(EnvironmentValues().loopColors.onBackground)
      .padding(.top, handle)
      .frame(width: width, height: size.height - origin.y + handle, alignment: .top)
      .background {
        LoopPanelFill()
          .clipShape(RoundedRectangle(cornerRadius: AppSheetMetrics.radius, style: .circular))
          .shadow(color: depth.shadow, radius: depth.radius, y: depth.offset)
      }
      .frame(width: size.width, height: size.height, alignment: .bottomTrailing)
    let reference = try #require(ImageRenderer(content: referenceView).cgImage)
    // Two rows of pixels must match one header followed by blank space. Skip corners and hairline.
    let rect = CGRect(x: origin.x + 12, y: origin.y + 14, width: width - 24, height: 128 - 18)
    func pixels(_ image: CGImage, _ rect: CGRect) throws -> Data {
      let crop = try #require(image.cropping(to: rect))
      let context = try #require(CGContext(data: nil, width: crop.width, height: crop.height, bitsPerComponent: 8,
        bytesPerRow: crop.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
      context.draw(crop, in: CGRect(origin: .zero, size: rect.size))
      return Data(bytes: try #require(context.data), count: context.bytesPerRow * crop.height)
    }
    let actual = try pixels(image, rect)
    let expected = try pixels(reference, rect)
    #expect(actual.count == expected.count)
    // The clipped, shadowed surface composites antialiased glyphs in a separate
    // pass. Keep the 8-bit channel tolerance tight and check the whole band.
    let errors = zip(actual, expected).map { abs(Int($0) - Int($1)) }
    #expect(errors.allSatisfy { $0 <= 3 })
    #expect(errors.reduce(0, +) < actual.count / 10)
  }
}
