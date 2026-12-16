import CoreModel
import Foundation
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LibraryScreens3RenderAddedTests {
  @Test func added_book_page_top_and_pinned_primary_render() throws {
    let book = slice56Book()
    let state = LibraryBookPageState(actionContext: .init(downloadableItemIds: [book.id], onAddToList: { _ in }))
    state.open(book)
    // Render the actual kit layout, header, top and footer; ImageRenderer cannot render a native modal.
    let view = AppSheetLayout(title: nil, height: .full, scrollsContent: false,
      headerContent: AnyView(LibraryBookPageHeader(state: state))) {
        VStack(spacing: 0) { LibraryBookPageTop(state: state); Spacer() }
      } primaryAction: { LibraryBookPagePrimaryAction(state: state) }
    try render56(view, "book-top-pinned", height: 700)
  }
  @Test func loopDetailPalettesAndProgress() throws {
    let book = slice56Book().copy {
      $0.format = .PDF
      $0.description = "A harvest that never ends. A letter, found in the hills above the coast, brings the family home."
    }
    for theme in DesignTokens.themes {
      let state = LibraryBookPageState(actionContext: .init(
        progressByItemId: [book.id: .init(label: "33%", fraction: 0.33, currentPage: 66, pageCount: 200)],
        downloadableItemIds: [book.id], onAddToList: { _ in }))
      state.open(book)
      state.expandable.update(book.description ?? "")
      let view = AppSheetLayout(title: nil, height: .full, scrollsContent: false,
        headerContent: AnyView(LibraryBookPageHeader(state: state))) {
          VStack(spacing: 0) {
            LibraryBookPageTop(state: state)
            LibraryBookPageAbout(state: state)
            Spacer(minLength: 0)
          }.fixedSize(horizontal: false, vertical: true)
            .frame(maxHeight: .infinity, alignment: .top).clipped()
        } primaryAction: { LibraryBookPagePrimaryAction(state: state) }
      try render56(view, "loop-" + theme.id.rawValue, height: 844, theme: theme)
    }
  }

  @Test func loopBookStates() throws {
    for name in ["long", "missing", "unread", "complete", "comic", "local"] {
      let book = slice56Book(source: name == "local" ? .LOCAL : .GRIMMORY).copy {
        if name == "long" { $0.title = "The Mountains Beyond the Silent Valley and Other Stories" }
        if name == "local" { $0.isLocalImport = true; $0.remoteId = nil; $0.format = .PDF }
        if name == "comic" {
          $0.format = .CBZ
          $0.bookMetadata = nil
          $0.comicMetadata = .init(series: "City Lights", issueNumber: "2")
        }
      }
      let finished = name == "complete"
      let progress = ItemProgressSummary(label: "100%", fraction: 1, currentPage: 200, pageCount: 200, isFinished: true)
      let state = LibraryBookPageState(actionContext: .init(
        progressByItemId: finished ? [book.id: progress] : [:],
        downloadableItemIds: name == "local" ? [] : [book.id], onAddToList: { _ in }))
      state.open(book)
      state.expandable.update(book.description ?? "")
      let view = AppSheetLayout(title: nil, height: .full, scrollsContent: false,
        headerContent: AnyView(LibraryBookPageHeader(state: state))) {
          VStack(spacing: 0) {
            LibraryBookPageTop(state: state)
            LibraryBookPageAbout(state: state)
            Spacer(minLength: 0)
          }.fixedSize(horizontal: false, vertical: true)
            .frame(maxHeight: .infinity, alignment: .top).clipped()
        } primaryAction: { LibraryBookPagePrimaryAction(state: state) }
      try render56(view, "state-" + name, height: 844)
    }
  }

  @Test func added_series_header_description_and_up_next_render() throws {
    let issue = ReadableItem(id: "issue", sourceType: .KAVITA, libraryId: "lib", title: "The first night", format: .CBZ,
      comicMetadata: .init(series: "Neon Ronin", issueNumber: "1"))
    let series = issue.copy { $0.id = "kavita:series:42"; $0.title = "Neon Ronin"; $0.description = "A city at night."; $0.issueCount = 3 }
    let screen = LibraryScreenState(input: .init(source: .KAVITA, browseContextKey: "render-series", items: [issue]))
    let state = LibrarySeriesPageState(series: series, issues: [issue], screen: screen)
    let view = VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
      LibraryHeaderBlock(header: state.header)
      LibrarySeriesPageTopContent(state: state)
      Spacer()
    }.padding(AppLayout.gutter)
    try render56(view, "series-header", height: 500)
  }
}
@MainActor private func render56<V: View>(_ view: V, _ name: String, height: CGFloat, theme: AppTheme = DesignTokens.graphite) throws {
  let content = view.frame(width: 393, height: height).appTheme(theme)
    .background(theme.colors[.background].color)
  let image = try #require(ImageRenderer(content: content).cgImage)
  #expect(image.width == 393 && image.height == Int(height))
  #expect(try screenPixelDifference(screenPixels(content), screenPixels(content)) <= 1)
  let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/slice56-renders")
  try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  let destination = try #require(CGImageDestinationCreateWithURL(root.appendingPathComponent(name + ".png") as CFURL, UTType.png.identifier as CFString, 1, nil))
  CGImageDestinationAddImage(destination, image, nil)
  #expect(CGImageDestinationFinalize(destination))
}
