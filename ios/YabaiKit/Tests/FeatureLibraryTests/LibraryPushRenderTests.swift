#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LibraryPushRenderTests {
  private func page(_ source: SourceType) -> LibraryPush {
    LibraryPush(screen: LibraryScreenState(input: .init(source: source, browseContextKey: source.rawValue)))
  }

  /// Deliberately oversize the jackets. A moving clip, even for one frame, paints blue on the paper.
  private func picture(size: CGSize, pane: CGFloat?, fold: LibraryFoldState,
                       old: LibraryPush, new: LibraryPush) -> some View {
    let edge = pane ?? 0
    let bar = libraryFoldBar
    let height = size.height - bar
    return ZStack(alignment: .topLeading) {
      Color.red
      Color.green.modifier(LibraryGroundCutout(push: new, fold: fold, pane: pane, top: bar))
      ForEach([old, new]) { push in
        ZStack(alignment: .topLeading) {
          Color.blue
            .frame(width: 128, height: height)
            .frame(width: pane ?? size.width, height: height)
            .modifier(LibraryPushedBooks(push: push, size: size, vertical: pane != nil,
                                         fold: pane == nil ? fold : nil, bar: 0))
          Color.clear
            .frame(width: size.width - edge, height: height)
            .modifier(LibraryPushedList(push: push, fold: fold, beside: pane != nil))
            .padding(.leading, edge)
        }
        .padding(.top, bar)
      }
    }
    .frame(width: size.width, height: size.height)
    .appTheme(DesignTokens.graphite)
  }

  @Test func noGroundOrJacketInsideEitherSheetThroughoutThePush() throws {
    let fold = LibraryFoldState(range: 310)
    let old = page(.LOCAL), new = page(.KAVITA)
    new.base = false
    for size in [CGSize(width: 390, height: 700), CGSize(width: 1000, height: 700)] {
      let pane = LibraryFoldWindow(size: size, status: 0, scale: 1).pane
      #expect((pane != nil) == (size.width > size.height))
      let x = Int(pane ?? 0)
      let y = Int(libraryFoldBar + (pane == nil ? fold.listTop : 0))
      let radius = Int(DesignTokens.Radius.radiusSheet.rounded(.up))
      for step in 0...4 {
        let fraction = Double(step) / 4
        old.side = -CGFloat(fraction)
        new.side = 1 - CGFloat(fraction)
        new.ground = fraction
        old.content = max(0, 1 - 4 * fraction)
        new.paper = max(0, (fraction - 0.25) / 0.75)
        let view = picture(size: size, pane: pane, fold: fold, old: old, new: new)
        let image = try #require(ImageRenderer(content: view).cgImage)
        try requirePaper(image, x: x, y: y, radius: radius)
      }
    }
  }

  private func requirePaper(_ image: CGImage, x: Int, y: Int, radius: Int) throws {
    try #require(image.bitsPerPixel == 32)
    let data = try #require(image.dataProvider?.data)
    let bytes = try #require(CFDataGetBytePtr(data))
    // Compare every pixel inside the straight edges, excluding the antialiased corner arcs.
    let reference = (image.height - 4) * image.bytesPerRow + (image.width - 4) * 4
    let channels = (0..<3).map { Int(bytes[reference + $0]) }
    try #require((channels.max() ?? 255) - (channels.min() ?? 0) < 70)
    var leaks = 0
    for row in (y + 1)..<image.height {
      let inset = row < y + 2 * radius ? 2 * radius : 1
      for column in (x + inset)..<(image.width - inset) {
        let offset = row * image.bytesPerRow + column * 4
        if abs(Int(bytes[offset]) - channels[0]) > 4
          || abs(Int(bytes[offset + 1]) - channels[1]) > 4
          || abs(Int(bytes[offset + 2]) - channels[2]) > 4 { leaks += 1 }
      }
    }
    #expect(leaks == 0)
  }

  @Test func arrivingFieldLeavesTheSheetAndItsRoundCornersInPlace() throws {
    let push = page(.GRIMMORY)
    push.base = false
    let fold = LibraryFoldState(range: 180)
    for pane: CGFloat? in [nil, 350] {
      let view = Color.green
        .modifier(LibraryGroundCutout(push: push, fold: fold, pane: pane, top: libraryFoldBar))
        .frame(width: 800, height: 560)
      let bitmap = NSBitmapImageRep(cgImage: try #require(ImageRenderer(content: view).cgImage))
      let x = Int(pane ?? 0)
      let y = Int(libraryFoldBar + (pane == nil ? fold.listTop : 0))
      let corner = try #require(bitmap.colorAt(x: x + 1, y: y + 1))
      let sheet = try #require(bitmap.colorAt(x: 600, y: y + 50))
      let field = try #require(bitmap.colorAt(x: 30, y: y - 10))
      #expect(corner.alphaComponent > 0.98 && field.alphaComponent > 0.98)
      #expect(sheet.alphaComponent < 0.01)
    }
  }
}
#endif
