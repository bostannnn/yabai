import CoreModel
import FeatureLibrary
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers
import YabaiUI

@testable import FeatureLists

@MainActor struct ListsScreenRendersAddedTest {
  let fixture = ListsBrowseTest()
  private var cover: ListCover {
    { item in AnyView(LibraryCover(item: item)) }
  }
  @Test func addedListsTopAt393() throws {
    let list = testList(name: "The Long Eclipse", entries: [entry("a", 0), entry("b", 1)])
    let next = UserListBook(entry: entry("b", 1), item: listBook("b"), progress: started(3))
    let state = try ListsScreenState(
      catalog: fixture.catalog(own: [fixture.wantToRead, list, fixture.smart]),
      underWay: .init(list: list, next: next, position: 2, count: 2, finishedCount: 1),
      actions: listsScreenActions())
    let screen = ListsScreen(state: state, contentTopInset: 0, cover: cover)
    // The exact production row renderer, mounted outside the native vertical scroll container.
    try render(
      VStack(alignment: .leading, spacing: 0) {
        ForEach(state.rows.prefix(4)) { row in
          if let first = row.cells.first, case .Places(let places) = first.cell {
            ListsPlacesRow(state: state, places: places).fixedSize().frame(
              width: 393 - appGutter() * 2, alignment: .leading
            ).clipped()
              .padding(.top, first.top).padding(.bottom, first.bottom)
          } else {
            screen.drawingRow(row, width: (393 - appGutter() * 2 - AppLayout.gridGap * 2) / 3)
          }
        }
      }.padding(.horizontal, appGutter()).padding(.top, AppLayout.contentTop), name: "lists-top")
  }
  @Test func finishedCoversAlignAcrossOneAndTwoLineTitles() throws {
    let list = testList(UserListIds.Finished, name: "Finished", kind: .Finished,
                        entries: [entry("a", 0), entry("b", 1), entry("c", 2)])
    var catalog = items("a", "b", "c")
    catalog["a"]?.title = "The Lighthouse at the Far End of the Northern Passage"
    catalog["b"]?.title = "Star Courier"
    catalog["c"]?.title = "The Last Night Train Across the Mountains"
    let state = try UserListPageState(list: list, books: list.books(catalog, [:]),
      onOpenBook: { _ in }, onEdit: {}, onFilters: { _ in })
    let page = UserListPage(state: state, contentTopInset: 0,
      cover: { _ in AnyView(Color(red: 1, green: 0, blue: 1)) }, onSetOrder: { _ in },
      onSetHideFinished: { _ in }, onRename: { _, _ in }, onDelete: {})
    let renderer = ImageRenderer(content: page.pageContent.frame(width: 402).appTheme(DesignTokens.paper))
    let image = try #require(renderer.cgImage)
    let data = try #require(image.dataProvider?.data)
    let bytes = try #require(CFDataGetBytePtr(data))
    // Scan upwards to skip the smaller header mosaic, stopping at the top of each cover.
    func coverTop(_ x: Int) -> Int? {
      var height = 0
      for y in (0..<image.height).reversed() {
        let i = y * image.bytesPerRow + x * image.bitsPerPixel / 8
        if bytes[i] > 220 && bytes[i + 1] < 30 && bytes[i + 2] > 220 {
          height += 1
        } else if height > 100 {
          return y + 1
        } else {
          height = 0
        }
      }
      return nil
    }
    let tops = try [75, 201, 327].map { try #require(coverTop($0)) }
    let first = try #require(tops.first)
    #expect(tops.allSatisfy { abs($0 - first) <= 1 }, "Cover tops at 1x: \(tops)")
  }

  @Test func addedListPageAt393() throws {
    let list = testList(
      name: "Gothic before bed", entries: [entry("a", 0), entry("b", 1), entry("missing", 2)])
    let state = try UserListPageState(
      list: list, books: list.books(items("a", "b"), ["a": finished()]), canSelect: true,
      onOpenBook: { _ in }, onEdit: {}, onAddBooks: {}, onFilters: { _ in })
    let page = UserListPage(
      state: state, contentTopInset: 0, cover: cover, onSetOrder: { _ in },
      onSetHideFinished: { _ in }, onRename: { _, _ in }, onDelete: {})
    try render(page.pageContent, name: "list-page")
  }
  @Test func addedAddToListAt393() throws {
    let list = testList(name: "Gothic before bed", entries: (0..<14).map { entry("\($0)", $0) })
    let state = AddToListState(
      items: [listBook("6")], lists: [fixture.wantToRead, list], serverLists: [fixture.readingList])
    try render(
      VStack(spacing: 0) {
        AppPanelHeader("Add to list", onClose: {})
        AddToListSheetContent(state: state, onSetInList: { _, _ in }, onNewList: {})
      }, name: "add-to-list")
  }
  private func render<V: View>(_ view: V, name: String) throws {
    let renderer = ImageRenderer(
      content: view.frame(width: 393).fixedSize(horizontal: false, vertical: true)
        .transaction {
          $0.animation = nil
          $0.disablesAnimations = true
        }
        .background(DesignTokens.graphite.colors.background.color).appTheme(DesignTokens.graphite))
    renderer.scale = 1
    let image = try #require(renderer.cgImage)
    #expect(image.width == 393)
    #expect(image.height > 200)
    let data = try #require(image.dataProvider?.data)
    let bytes = try #require(CFDataGetBytePtr(data))
    #expect(Set(stride(from: 0, to: CFDataGetLength(data), by: 4).map { bytes[$0] }).count > 20)
    let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(
        ".build/slice59-renders")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let destination = try #require(
      CGImageDestinationCreateWithURL(
        directory.appendingPathComponent(name + ".png") as CFURL, UTType.png.identifier as CFString,
        1, nil))
    CGImageDestinationAddImage(destination, image, nil)
    #expect(CGImageDestinationFinalize(destination))
  }
}
