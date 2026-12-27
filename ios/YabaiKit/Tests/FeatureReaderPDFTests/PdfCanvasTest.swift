import FeatureReaderCore
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureReaderPDF

@MainActor struct PdfCanvasTest {
  @Test func pageAndNeighbourUseTheSameDarkSurroundInEveryTheme() throws {
    let scope = ReaderTaskScope()
    defer { scope.cancel() }
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope)
    let size = ReaderIntSize(width: 160, height: 240)
    screen.installInfo(.Ready(pageCount: 2))
    screen.configureViewport(size: size, landscape: false, displayScale: 1)
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let paper = try #require(CGContext(data: nil, width: 120, height: 180, bitsPerComponent: 8,
      bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    paper.setFillColor(CGColor(gray: 1, alpha: 1))
    paper.fill(CGRect(x: 0, y: 0, width: 120, height: 180))
    let bitmap = try #require(paper.makeImage())
    screen.acceptRender(.Ready(.init(bitmap: bitmap, pageIndex: 0)), targetPage: 0)
    #expect(DesignTokens.themes.count == 11)
    for theme in DesignTokens.themes {
      let colors = theme.comicReaderPageColors
      let canvas = colors.page.readerLuminance
      #expect(canvas < 0.1)
      #expect((colors.text.readerLuminance + 0.05) / (canvas + 0.05) > 7)
      let page = PdfPageViewport(screen: screen, window: CGSize(width: 160, height: 240), displayScale: 1)
      let neighbour = PdfNeighbourPage(screen: screen, index: 1, window: size)
      let current = try #require(ImageRenderer(content: page.environment(\.appTheme, theme)).cgImage)
      let adjacent = try #require(ImageRenderer(content: neighbour.environment(\.appTheme, theme)).cgImage)
      let surround = try pdfPixel(current, x: 1, y: 120)
      #expect(try pdfPixel(adjacent, x: 1, y: 120) == surround)
      #expect(surround[3] == 255)
      for (byte, component) in zip(surround, [colors.page.red, colors.page.green, colors.page.blue]) {
        #expect(abs(Double(byte) / 255 - component) < 0.01, "\(theme.id)")
      }
      let center = try pdfPixel(current, x: 80, y: 120)
      #expect(center == [255, 255, 255, 255], "\(theme.id)")
    }
  }
}
