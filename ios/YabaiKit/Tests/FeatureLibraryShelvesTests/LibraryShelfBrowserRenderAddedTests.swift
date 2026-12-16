import CoreModel
import FeatureLibrary
import Foundation
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers
import YabaiUI
@testable import FeatureLibraryShelves

@MainActor struct LibraryShelfBrowserRenderAddedTests {
  @Test func added_see_all_grid_render() throws {
    let state = try LibraryShelfItemsBrowserState(shelves: browserShelves(["1", "2", "3"]), kind: .ContinueReading)
    try render(VStack(spacing: AppLayout.gridGap) {
      Text(state.kind.title).appTextStyle(DesignTokens.Typography.panelTitle)
      // ImageRenderer cannot draw the native horizontal scroll view; render its exact tab content.
      ShelfBrowserTabs(state: state).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, AppLayout.gutter)
      ShelfBrowserGrid(state: state, availableWidth: 393 - AppLayout.gutter * 2).padding(.horizontal, AppLayout.gutter)
      Spacer()
    }, name: "shelf-grid")
  }
  @Test func added_see_all_list_render() throws {
    let state = try LibraryShelfItemsBrowserState(shelves: browserShelves(["1", "2", "3"]), kind: .ContinueReading)
    state.selectOption(section: "layout", option: "list")
    try render(VStack(spacing: AppLayout.gridGap) {
      Text(state.kind.title).appTextStyle(DesignTokens.Typography.panelTitle)
      ShelfBrowserTabs(state: state).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, AppLayout.gutter)
      ShelfBrowserList(state: state)
      Spacer()
    }, name: "shelf-list")
  }
  private func render<V: View>(_ view: V, name: String) throws {
    let content = view.padding(.vertical, AppLayout.gutter).frame(width: 393, height: 650).appTheme(DesignTokens.graphite)
      .background(DesignTokens.graphite.colors[.background].color)
    let a = try #require(ImageRenderer(content: content).cgImage)
    let b = try #require(ImageRenderer(content: content).cgImage)
    #expect(a.width == 393 && a.height == 650)
    let ad = try #require(a.dataProvider?.data) as Data
    let bd = try #require(b.dataProvider?.data) as Data
    #expect(ad.count == bd.count)
    #expect(zip(ad, bd).allSatisfy { abs(Int($0) - Int($1)) <= 1 })
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/slice56-renders")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let destination = try #require(CGImageDestinationCreateWithURL(root.appendingPathComponent(name + ".png") as CFURL, UTType.png.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(destination, a, nil)
    #expect(CGImageDestinationFinalize(destination))
  }
}
