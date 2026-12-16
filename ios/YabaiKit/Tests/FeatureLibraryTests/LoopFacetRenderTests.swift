#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI

@testable import FeatureLibrary

@MainActor struct LoopFacetRenderTests {
  @Test func facetDetailsAndRangeCommit() async throws {
    let places = ["Japan", "England", "Portugal"]
    let times = ["1920s", "1960s", "Present day"]
    let genres = ["Art", "Fantasy", "Fiction"]
    let values = places + times + genres
    let counts = ModelStringMap(values.map { ($0.lowercased(), 4) })
    let histogram = LibraryPageHistogram(bars: [0, 0, 0, 0, 0, 2, 4, 3, 5, 6, 3, 2, 2, 1, 0, 0])
    let facets = LibraryFilterFacets(
      genres: genres, places: places, times: times,
      counts: .init(genres: counts, places: counts, times: counts), pages: histogram)
    let scenes: [(LibraryFilterPanel, String)] = [
      (.SetIn, "place"), (.When, "era"), (.Genre, "facet"), (.Pages, "pages"),
    ]
    let state = LibraryFilterSheetState(
      panels: scenes.map { $0.0 }, facets: facets, shownCount: 12, totalCount: 26)
    for (panel, scene) in scenes {
      state.open(at: panel)
      #expect(state.page == panel)
      if panel == .Pages {
        state.pagesState.setText("150", upper: false)
        state.pagesState.commit(upper: false)
        state.pagesState.setText("500", upper: true)
        state.pagesState.commit(upper: true)
        #expect(state.filters.pages?.min == 150 && state.filters.pages?.max == 500)
      }
      let sheet = LibraryFilterSheet(state: state, seriesCovers: nil, dialog: nil, docked: true)
      try await mount(sheet, scene)
      if panel == .SetIn { state.toggle(panel, value: "Japan") }
      state.back()
      #expect(state.page == nil && state.filters.places.contains("Japan"))
    }
  }

  private func mount<V: View>(_ view: V, _ name: String) async throws {
    let frame = CGRect(x: 0, y: 0, width: 393, height: 852)
    let content = view.frame(width: frame.width, height: frame.height)
      .background(DesignTokens.graphite.colors.background.color)
      .appTheme(DesignTokens.graphite).environment(\._accessibilityReduceMotion, true)
    let host = NSHostingView(rootView: content)
    let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    window.orderFront(nil)
    defer { window.orderOut(nil); window.contentView = nil }
    host.layoutSubtreeIfNeeded()
    try await Task.sleep(for: .milliseconds(100))
    host.layoutSubtreeIfNeeded()
    let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: image)
    let data = try #require(image.representation(using: .png, properties: [:]))
    #expect(image.pixelsWide >= 393 && image.pixelsHigh >= 852)
    let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/slice59-renders")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try data.write(to: directory.appendingPathComponent("filter-" + name + ".png"))
  }
}
#endif
