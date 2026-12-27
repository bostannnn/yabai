#if os(macOS) && DEBUG
import AppKit
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLibrary
@testable import YabaiApp

@MainActor struct LoopLibraryGalleryTests {
  @Test func allPicturesAndLargeText() throws {
    let themes = [("graphite", DesignTokens.graphite), ("paper", DesignTokens.paper),
                  ("highContrast", DesignTokens.highContrast)]
    for state in GalleryFoldState.allCases {
      for (name, theme) in themes {
        let gallery = try #require(LoopPileGallery(arguments: [
          "-YabaiPileGallery", URL(fileURLWithPath: #filePath).deletingLastPathComponent().path, "-YabaiPileScene", "library",
          "-YabaiPileTheme", name, "-YabaiFoldState", state.rawValue
        ]))
        #expect(gallery.foldState == state && gallery.theme.id == theme.id)
        for (width, type) in [(393, DynamicTypeSize.large), (320, .accessibility2), (393, .accessibility2)] {
          try autoreleasepool {
            try render(gallery, width: width, type: type)
          }
        }
      }
    }
  }

  private func render(_ gallery: LoopPileGallery, width: Int, type: DynamicTypeSize) throws {
    let state = gallery.foldState
    let size = CGSize(width: width, height: 800)
    let scale = type.phoneBodyPoints / 17
    let page = gallery.libraryPage(size: size, status: 52, scale: Float(scale))
    let words = page.words.first
    let metrics = page.metrics
    let touch = LibraryPileTouch()
    let art = gallery.libraryArt
    var drawn: [String] = []
    // ImageRenderer cannot render a native scroll view. Draw its actual children at
    // the initial position, with nothing covering a word that runs past the edge.
    let header = ZStack(alignment: .top) {
      LibraryPileLayer(page: page, touch: touch, art: art)
      LibraryFoldBar(page: page)
      LibraryPileWindow(page: page, touch: touch, gap: AppLayout.gridGap, art: art)
        .offset(y: libraryFoldBar - page.fold.offset)
    }
    .frame(width: size.width, height: size.height)
    .environment(\.pileBody, PileBodyProbe { drawn.append($0) })
    .environment(\.phonePreviewScale, scale)
    .dynamicTypeSize(type)
    .appTheme(gallery.theme)
    let image = try #require(ImageRenderer(content: header).cgImage)
    try #require(image.width == width && image.height == 800 && image.bitsPerPixel == 32)
    let data = try #require(image.dataProvider?.data)
    let bytes = try #require(CFDataGetBytePtr(data))
    // White ink on the field. Only inspect the words' band, away from jackets and shadows.
    func ink(_ range: Range<Int>) -> Bool {
      for y in range where y >= 0 && y < image.height {
        for x in 0..<width {
          let i = y * image.bytesPerRow + x * 4
          if min(bytes[i], bytes[i + 1], bytes[i + 2]) > 155 { return true }
        }
      }
      return false
    }
    let bottom = Int(ceil(metrics.height + page.fold.pulled))
    #expect(!ink(bottom..<(bottom + 30)), "Overflow in \(state), \(width), \(type)")
    switch state {
    case .held:
      #expect(page.fold.held && page.fold.progress == 1)
      #expect(!ink(0..<bottom), "Held in \(gallery.theme.id) at \(width)")
    case .half:
      #expect(!page.fold.held && page.fold.progress == 0.5)
      // The jacket and its bright rim are still present between the two text bands.
      let at = metrics.coverAt(0.5)
      let halfHeight = metrics.cover.height * CGFloat(at.scale) / 2
      let above = max(0, Int(at.centerY - halfHeight) - 2)
      let below = min(bottom, Int(ceil(at.centerY + halfHeight)) + 2)
      #expect(!ink(0..<above) && !ink(below..<bottom))
    case .up:
      #expect(drawn.contains("bar Glass Meridian"))
      #expect(ink(0..<59) && !ink(59..<bottom))
    case .none:
      #expect(words == nil && !page.isLoading)
      #expect(drawn.contains("Nothing in progress"))
      #expect(ink(59..<bottom))
    case .loading:
      #expect(words == nil && page.isLoading)
      #expect(!ink(59..<bottom))
    default:
      let front = try #require(words)
      #expect(drawn.contains(front.title))
      let top = Int(ceil(metrics.wordsTop + page.fold.pulled))
      #expect(ink(top..<bottom))
      let label = BookWords(words: front, metrics: metrics)
        .frame(width: size.width).environment(\.phonePreviewScale, scale)
        .dynamicTypeSize(type).appTheme(gallery.theme)
      let measured = try #require(ImageRenderer(content: label).cgImage)
      #expect(measured.width == width && top + measured.height <= bottom,
              "No room for \(front.spoken) at \(width), \(type)")
      if type == .accessibility2 { #expect(metrics.stacked) }
      switch state {
      case .two: #expect(page.books.count == 2)
      case .one: #expect(page.books.count == 1)
      case .pulled: #expect(page.fold.pulled == 60)
      case .unread: #expect(front.facts == ["Not started", "200 pages"] && front.action == "Read")
      case .issues:
        #expect(front.line == "Issue 4 of 12" && front.series?.count == 12)
        #expect(front.facts.last == "8 more after it")
      case .manyIssues:
        #expect(front.line == "Issue 4" && front.series == nil)
        #expect(front.facts.last == "4 of 30")
      case .order:
        #expect(front.line == "Next in Orbit · 2 of 5" && front.action == "Read next")
        #expect(front.facts == ["Then The Salt Orchard"])
      case .longTitle: #expect(front.spoken.contains("Cartographers of the Southern Ocean"))
      case .open:
        #expect(front.spoken == "Glass Meridian, J. R. Okafor, 33%, Page 66 of 200, 1 h 35 min left")
      default: break
      }
    }
  }
}
#endif
