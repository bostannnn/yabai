#if os(macOS) && DEBUG
import AppKit
import CoreModel
import SwiftUI
import Synchronization
import Testing
import YabaiUI
@testable import FeatureLibrary

@MainActor private final class FoldProbe {
  var covers = 0
  var titles: [String: Int] = [:]
  func record(_ key: String) { titles[key, default: 0] += 1 }
}

private struct CountedJacket: View {
  let probe: FoldProbe
  var body: some View {
    probe.covers += 1
    return Color.orange
  }
}

private final class MissingPixels: LibraryCoverPixelSource {
  let calls = Mutex(0)
  func smallCoverPixels(imageUrl: String, width: Int, height: Int) async -> [Int32]? {
    calls.withLock { $0 += 1 }
    return nil
  }
}

@MainActor struct LibraryFoldHeaderTest {
  @Test func largePileTitleUsesSpareLinesWithoutCoveringTheList() throws {
    let metrics = libraryFoldMetrics(width: 375, height: 667, statusBar: 20, fontScale: 2)
    func height(_ title: String, line: String?, facts: [String]) throws -> CGFloat {
      let words = LibraryPileWords(title: title, line: line, share: 0.4, series: nil, facts: facts,
                                   action: "Continue", spoken: title)
      let view = BookWords(words: words, metrics: metrics).frame(width: metrics.width)
        .dynamicTypeSize(.accessibility2).environment(\.phonePreviewScale, 2)
      return CGFloat(try #require(ImageRenderer(content: view).cgImage).height)
    }
    let facts = ["40%", "Page 24", "1 h left"]
    let long = "A Long Voyage Across the Sea to the Island of Lost Books"
    let two = try height("Winter Reading Club", line: nil, facts: facts)
    let wrapped = try height(long, line: nil, facts: facts)
    #expect(wrapped > two)
    #expect(metrics.wordsTop + wrapped <= metrics.height)
    #expect(try metrics.wordsTop + height(long, line: "A. Writer", facts: facts) <= metrics.height)
  }

  private func page(_ count: Int) -> LibraryFoldPage {
    let page = LibraryFoldPage()
    let books = (0..<count).map { index in
      let item = screenItem(String(index), title: "Title \(index)", format: .EPUB)
      return LibraryPileBook(entry: LibraryPileEntry(item: item, progress: nil, lastReadAtEpochMillis: 0))
    }
    page.update(LibraryPile(books: books))
    page.measure(size: CGSize(width: 393, height: 700), statusBar: 47, fontScale: 1)
    return page
  }

  @Test(arguments: [false, true])
  func removingFrontLastAndAllBooksBetweenFramesAndMidTurn(reduceMotion: Bool) async throws {
    for turning in [false, true] {
      let page = page(8)
      var books = page.books
      var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "reading", items: books.map(\.item))
      input.filters = .init(readingStatuses: [.IN_PROGRESS])
      input.foldPage = page
      let screen = LibraryScreenState(input: input)
      let probe = FoldProbe()
      let mount = ScreenTestMount(LibraryScreen(state: screen)
        .environment(\._accessibilityReduceMotion, reduceMotion)
        .environment(\.pileBody, PileBodyProbe(probe.record)))
      defer { mount.close() }
      try await mount.settle { probe.titles["layer"] != nil && page.metrics.width > 0 }
      let initial = try mount.pixels()
      for step in 0..<3 {
        if turning {
          page.pile.take()
          page.pile.pull(0.42)
          #expect(page.pile.isMoving)
          _ = try mount.pixels()
        }
        switch step {
        case 0: books.remove(at: page.pile.front)
        case 1: books.removeLast()
        default: books.removeAll()
        }
        page.update(.init(books: books))
        input.items = books.map(\.item)
        screen.update(input)
        _ = try mount.pixels()
        if turning {
          #expect(page.books.count > books.count)
          page.pile.turnBy(1)
        }
        try await mount.settle { !page.pile.isMoving && page.books.count == books.count }
        #expect(page.books.map(\.item) == input.items && page.pile.count == books.count)
        if books.isEmpty { #expect(page.front == nil) }
        else {
          let front = try #require(page.front)
          #expect(books.contains { $0.item.id == front.item.id })
        }
        #expect(screen.input.filters.libraryView(.KAVITA) == .InProgress)
        #expect(try !mount.pixels().isEmpty)
      }
      #expect(try mount.pixels() != initial)
    }
  }

  @Test func thirtyScrollAndSwipeFramesKeepTheSameBodies() throws {
    let page = page(8)
    let probe = FoldProbe()
    let art = LibraryPileArt(picture: { _ in AnyView(CountedJacket(probe: probe)) },
                             tones: { _ in loopCoverTones(nil) })
    let view = ZStack(alignment: .top) {
      LibraryPileLayer(page: page, touch: LibraryPileTouch(), art: art)
      LibraryFoldBar(page: page)
    }.environment(\.pileBody, PileBodyProbe(probe.record))
      .environment(\._accessibilityReduceMotion, false)
      .frame(width: 393, height: 700)
    let mount = ScreenTestMount(view)
    defer { mount.close() }
    func frame() {
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
      mount.host.layoutSubtreeIfNeeded()
      mount.host.displayIfNeeded()
    }
    frame()
    let rest = try mount.pixels()
    let before = probe.titles
    let covers = probe.covers
    #expect(covers >= 7)
    for key in ["layer", "Title 0", "bar Title 0"] { #expect(before[key] != nil) }
    for step in 1...30 {
      page.fold.move(to: page.fold.range * CGFloat(step) / 30)
      frame()
    }
    let folded = try mount.pixels()
    #expect(rest != folded)
    #expect(probe.covers == covers)
    #expect(probe.titles == before)

    page.fold.move(to: 0)
    frame()
    let open = probe.titles
    page.pile.take()
    for step in 1...30 {
      page.pile.pull(Float(step) * 0.014)
      frame()
    }
    #expect(page.pile.position > 0.4 && page.pile.front == 0)
    #expect(try mount.pixels() != rest)
    #expect(probe.covers == covers)
    #expect(probe.titles == open)
    page.pile.pull(0.72)
    frame()
    #expect(page.pile.front == 1)
    #expect(probe.titles["Title 2"] != nil)
    #expect(probe.titles["layer"] == before["layer"])
  }

  @Test func aFailedPaletteWaitsForANewGeneration() async throws {
    let page = page(1)
    let pixels = MissingPixels()
    let cache = LibraryCoverPalettes(cacheDirectory: URL.temporaryDirectory.appendingPathComponent(UUID().uuidString),
                                     pixelSource: pixels)
    let touch = LibraryPileTouch()
    let art = LibraryPileArt(provider: { _, _ in "missing" }, picture: { _ in AnyView(Color.gray) })
    func layer(_ generation: Int64) -> some View {
      LibraryPileLayer(page: page, touch: touch, art: art)
        .environment(\.libraryCoverPalettes, cache).environment(\.libraryCoverGeneration, generation)
        .frame(width: 393, height: 700)
    }
    let mount = ScreenTestMount(layer(0))
    defer { mount.close() }
    try await mount.settle { pixels.calls.withLock { $0 } > 0 }
    for step in 1...6 {
      page.fold.move(to: CGFloat(step) * 20)
      mount.host.layoutSubtreeIfNeeded()
      await Task.yield()
    }
    #expect(pixels.calls.withLock { $0 } == 1)
    mount.host.rootView = layer(1)
    try await mount.settle { pixels.calls.withLock { $0 } > 1 }
    #expect(pixels.calls.withLock { $0 } == 2)
  }

  @Test func smallCoverEndsTwentyFromTheStartInBothDirections() throws {
    let page = page(1)
    page.fold.move(to: page.fold.range)
    let red = Color(.sRGB, red: 1, green: 0, blue: 0)
    let art = LibraryPileArt(picture: { _ in AnyView(red) }, tones: { _ in loopCoverTones(nil) })
    let at = page.metrics.coverAt(1)
    let width = page.metrics.cover.width * CGFloat(at.scale)
    #expect(abs(width - 34) < 0.001)
    #expect(abs(at.centerX - width / 2 - 20) < 0.001)
    for rtl in [false, true] {
      let layer = LibraryPileLayer(page: page, touch: LibraryPileTouch(), art: art)
        .frame(width: 393, height: 700).appTheme(DesignTokens.graphite)
        .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
        .frame(height: libraryFoldBar, alignment: .top).clipped()
      let renderer = ImageRenderer(content: layer)
      renderer.scale = 4
      let image = try #require(renderer.cgImage)
      try #require(image.bitsPerPixel == 32 && image.width == 393 * 4)
      let data = try #require(image.dataProvider?.data)
      let bytes = try #require(CFDataGetBytePtr(data))
      // At the bar's centre the red jacket is the only saturated material.
      // Measure both edges independently, allowing one raster point for antialiasing.
      let stripe = (0..<image.width).filter { x in
        let i = (image.height / 2) * image.bytesPerRow + x * 4
        return abs(Int(bytes[i]) - Int(bytes[i + 2])) > 105
      }
      let left = CGFloat(try #require(stripe.first)) / renderer.scale
      let right = CGFloat(try #require(stripe.last) + 1) / renderer.scale
      let inset = rtl ? 393 - right : left
      #expect(abs(inset - 20) <= 1)
      #expect(abs(right - left - 34) <= 1)
    }
  }

  @Test func theHeadingTucksTheTargetsAndTheWindowPaysTheGap() throws {
    let page = page(2)
    let row = LibraryFoldHeading { Rectangle().frame(height: 48) }
    let window = LibraryPileWindow(page: page, touch: LibraryPileTouch(), gap: 16, art: LibraryPileArt())
    let heading = NSHostingView(rootView: row.frame(width: 393))
    let first = NSHostingView(rootView: window.frame(width: 393))
    #expect(heading.fittingSize.height == 48 + AppLayout.gridGap - 10)
    #expect(abs(first.fittingSize.height + 16 - page.fold.range) < 1)
  }
}
#endif
