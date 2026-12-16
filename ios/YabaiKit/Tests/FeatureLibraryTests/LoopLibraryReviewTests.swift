#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LoopLibraryReviewTests {
  @Test func optionsAndBulk() async throws {
    try await capture(AppSheetLayout(title: "Library options", height: .content) {
      LibraryOptionRows(refresh: .init(enabled: true, refreshing: false, onRefresh: {}), onImportFile: {}, onSelect: {}) { $0() }
    }, "options")
    try await capture(AppSheetLayout(title: "Selected titles", subtitle: "2 selected", height: .content) {
      LibraryBulkRows { _ in }
    }, "bulk")
  }

  @Test func aboutAndRelated() async throws {
    var first = slice56Book()
    first.description = String(repeating: "A harvest that never ends. The tide changes each morning. ", count: 6)
    var second = slice56Book("2")
    second.title = "Winter Birds"
    let page = LibraryBookPageState(relatedPool: [first, second])
    page.open(first)
    try await page.resolveRelated()
    try await capture(AppSheetLayout(title: nil, height: .full,
      headerContent: AnyView(LibraryBookPageHeader(state: page))) {
      LibraryBookPageAbout(state: page)
    } primaryAction: { LibraryBookPagePrimaryAction(state: page) }, "about")
    page.showRelated(second)
    #expect(page.canGoBack && page.item == second)
    try await capture(AppSheetLayout(title: nil, height: .full, scrollsContent: false,
      headerContent: AnyView(LibraryBookPageHeader(state: page))) {
      LibraryBookPageContent(state: page)
    } primaryAction: { LibraryBookPagePrimaryAction(state: page) }, "related")
    page.back()
    #expect(page.item == first)
    let local = ReadableItem(id: "pdf", sourceType: .LOCAL, libraryId: "test", title: "Winter Birds", format: .PDF)
    try await capture(LibraryDeleteImportedItemDialog(item: local, onDismiss: {}, onConfirmDelete: { _ in })
      .padding(AppLayout.dialogInset), "remove")
  }

  @Test func alphabetAndCompactCovers() async throws {
    let books = ["1", "Apple", "Blue", "Copper", "Golden", "Ink", "Jade", "Mint", "Night", "Sky", "Winter", "Янтарь"].flatMap { word in
      (1...4).map { i in ReadableItem(id: word + String(i), sourceType: .GRIMMORY, libraryId: "test",
                                     title: word + " " + String(i), format: .EPUB) }
    }
    var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "test", items: books)
    input.sortMode = .TITLE
    input.gridCellSizeDp = 140
    try await capture(LibraryScreen(state: LibraryScreenState(input: input, callbacks: .init())), "alpha")
    input.gridCellSizeDp = 70
    try await capture(LibraryScreen(state: LibraryScreenState(input: input, callbacks: .init())), "small")
  }

  private func capture(_ view: some View, _ name: String) async throws {
    let size = CGSize(width: 393, height: 852)
    let content = view.frame(width: size.width, height: size.height, alignment: .top)
      .background(DesignTokens.graphite.colors.background.color)
      .appTheme(DesignTokens.graphite).environment(\._accessibilityReduceMotion, true)
    let host = NSHostingView(rootView: content)
    let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    window.orderFront(nil)
    defer { window.orderOut(nil); window.contentView = nil }
    host.layoutSubtreeIfNeeded()
    try await Task.sleep(for: .milliseconds(260))
    host.layoutSubtreeIfNeeded()
    let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: image)
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent(".build/review60-core")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let data = try #require(image.representation(using: .png, properties: [:]))
    try data.write(to: folder.appendingPathComponent(name + ".png"))
  }
}
#endif
