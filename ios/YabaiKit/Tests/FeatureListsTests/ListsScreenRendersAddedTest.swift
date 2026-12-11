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
        AppPanelHeader("Add to list", subtitle: state.subtitle, onClose: {})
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
