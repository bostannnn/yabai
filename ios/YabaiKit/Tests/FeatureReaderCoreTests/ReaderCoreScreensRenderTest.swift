import CoreModel
import SwiftUI
import Testing
import YabaiUI

@testable import FeatureReaderCore

@Suite(.serialized) @MainActor struct ReaderCoreScreensRenderTest {
  @Test("Added: reader bars and dock render at Kotlin dimensions") func bars() throws {
    let bar = ImageRenderer(
      content: ReaderTopBar(
        title: "The Lantern Keepers", subtitle: "Chapter 4 · Mira Kalden", onBack: {}
      ).frame(width: 377))
    let barImage = try #require(bar.cgImage)
    #expect(barImage.width == 377 && barImage.height == 56)
    let dock = ImageRenderer(
      content: ReaderDock {
        ReaderBarButton(.pages, onClick: {})
        ReaderDockProgress(progress: 0.5, percentLabel: "50%", positionLabel: "2–3 / 8",
          page: 2, pageCount: 8, onPageTurn: { _ in })
      }.frame(width: 377))
    #expect(try #require(dock.cgImage).height == 60)
    let withStrip = ImageRenderer(
      content: ReaderDock(strip: { Rectangle().frame(height: 70) }) { Text("row") }.frame(
        width: 377))
    #expect(try #require(withStrip.cgImage).height == 140)
  }
  @Test("A live overlay places its trailing control at the safe edge after both rotations")
  func rotatedBars() throws {
    // Match W12's 440 x 956 window. Mark the action so this verifies the painted bar
    // independently of the accessibility frames and taps checked by the UI test.
    let renderer = ImageRenderer(
      content: ImmersiveReaderOverlay(
        overlayState: ReaderOverlayState(), autoHideDelayMillis: 0, glass: false
      ) {
        Color.black
      } overlay: {
        ReaderChromeFrame(panelOpen: false, onDismissPanel: {}) {
          ReaderTopBar(title: "Harbour Lights", onBack: {}) {
            Color(.sRGB, red: 1, green: 0, blue: 0).frame(width: 42, height: 42)
          }
        } dock: {
          ReaderDock { Spacer() }
        } panels: { _ in }
      })
    let portrait = CGSize(width: 440, height: 860)
    let landscape = CGSize(width: 832, height: 419)
    for size in [portrait, landscape, portrait] {
      renderer.proposedSize = ProposedViewSize(size)
      let image = try #require(renderer.cgImage)
      #expect(CGSize(width: image.width, height: image.height) == size)
      // Safe edge minus inset, horizontal bar padding and half of a 42 pt button.
      let center = CGPoint(x: size.width - 36, y: 36)
      let sample = try #require(image.cropping(to: CGRect(origin: center, size: .init(width: 1, height: 1))))
      let context = try #require(CGContext(
        data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
      context.draw(sample, in: CGRect(x: 0, y: 0, width: 1, height: 1))
      try withExtendedLifetime(context) {
        let pixel = try #require(context.data?.assumingMemoryBound(to: UInt8.self))
        #expect(pixel[0] > 240 && pixel[1] < 15 && pixel[2] < 15)
      }
    }
  }

  @Test("Reader glass affects the toolbar while modal paper and dimming stay consistent")
  func panelAndToolbarMaterials() throws {
    func render<V: View>(_ view: V, glass: Bool) throws -> Data {
      let renderer = ImageRenderer(content: view.environment(\.readerGlassEnabled, glass))
      let image = try #require(renderer.cgImage)
      let data = try #require(image.dataProvider?.data)
      return data as Data
    }
    let panel = ReaderPanel(
      visible: true, placement: .end, width: 360,
      slot: .init(sheetMaxHeight: 490, topBarInset: 74, windowHeight: 700),
      title: "Reading settings", onDismissRequest: {}
    ) { Text("Layout").frame(height: 120) }.frame(width: 393, height: 700)
    let bar = ReaderTopBar(title: "The Lantern Keepers", onBack: {}).frame(width: 377)
    // ImageRenderer dithers gradients by up to 1 per channel between renders (Decisions, slice 48).
    func largestChannelDifference(_ a: Data, _ b: Data) -> Int {
      guard a.count == b.count else { return Int.max }
      return zip(a, b).reduce(0) { max($0, abs(Int($1.0) - Int($1.1))) }
    }
    let glassOff = try render(panel, glass: false)
    #expect(largestChannelDifference(glassOff, try render(panel, glass: true)) <= 1)
    #expect(largestChannelDifference(try render(bar, glass: false), try render(bar, glass: true)) > 1)
  }
  @Test("Added: page labels and indicator render on both paper and image") func labels() throws {
    for style: ReaderPageNumberStyle in [
      .OnImage, .OnPaper(color: ReaderColor(ReaderPageColor.Paper.colors.number)),
    ] {
      let renderer = ImageRenderer(
        content: ReaderPageNumbers(
          numbers: [
            .init(label: "4", centerFraction: 0.25), .init(label: "5", centerFraction: 0.75),
          ], style: style
        ).frame(width: 393, height: 40))
      let image = try #require(renderer.cgImage)
      #expect(image.width == 393 && image.height == 40)
    }
  }
  @Test("Added: factory selection takes the first match and unsupported returns none")
  func factories() {
    let a = formatReaderFactory(formats: [.EPUB], chrome: .Immersive, id: "first") { _, _, _ in
      EmptyView()
    }
    let b = formatReaderFactory(formats: [.EPUB, .PDF], chrome: .Standard, id: "second") {
      _, _, _ in EmptyView()
    }
    #expect(readerFactoryIndex(item: testBook(), factories: [a, b]) == 0)
    #expect(readerFactoryIndex(item: testBook(), factories: []) == nil)
    #expect(a.chrome == .Immersive && b.chrome == .Standard)
  }
  @Test("Added: page palettes convert without losing alpha and use the exact Kotlin channels")
  func palettes() {
    #expect(ReaderPageColor.allCases.map(\.label) == ["Paper", "Sepia", "Grey", "Dusk", "Black"])
    #expect(ReaderPageColor.allCases.map { $0.colors.isLight } == [true, true, true, false, false])
    expectNear(ReaderColor(ReaderPageColor.Paper.colors.page).red, 250 / 255)
    let color = ReaderColor(red: 0.25, green: 0.5, blue: 0.75, alpha: 0.125)
    #expect(ReaderColor(color.pageColor) == color)
    #expect(
      appReaderPageColors(theme: DesignTokens.paper).page == DesignTokens.paper.colors[.background])
    #expect(
      DesignTokens.graphite.readerErrorTheme(ReaderPageColor.Paper.colors).colors[.onSurfaceVariant]
        == ReaderPageColor.Paper.colors.text.replacingAlpha(0.72))
  }
}
