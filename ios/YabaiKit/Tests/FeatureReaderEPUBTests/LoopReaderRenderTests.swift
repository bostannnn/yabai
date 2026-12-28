#if os(macOS)
import AppKit
import CoreModel
import FeatureReaderCore
import SwiftUI
import Testing
import YabaiUI

@testable import FeatureReaderEPUB

/// Render the production panels in a real host, including native scroll containers and text fields.
@MainActor @Suite(.serialized) struct LoopReaderRenderTests {
  @Test func readerSettingsAndContents() throws {
    let h = try EpubScreenHarness()
    defer { h.close() }
    let screen = h.screen
    screen.panels.toggle(.preferences)
    #expect(EpubPreferencesTab.allCases.map(\.label) == ["Text", "Spacing", "Page", "Layout"])
    for tab in EpubPreferencesTab.allCases {
      screen.panels.selectedTab = tab
      let name = tab == .Page ? "paper" : tab.label.lowercased()
      try capture(EpubPreferencesPaneContent(screen: screen), name)
    }
    screen.panels.fontPickerOpen = true
    try capture(EpubPreferencesPaneContent(screen: screen), "fonts")
    screen.panels.toggle(.contents)
    try capture(EpubReaderChrome(screen: screen), "chapters")
    screen.panels.close()
    try capture(EpubReaderChrome(screen: screen), "chrome")
  }

  /// For the eye: chapter ticks on both sides of the knob, mirrored, and in a book with very many chapters.
  @Test func chapterTicks() throws {
    let marks: [[Float]] = [[0.08, 0.17, 0.31, 0.36, 0.52, 0.66, 0.81, 0.9], (1..<120).map { Float($0) / 120 }, []]
    let dock = VStack(spacing: 18) {
      ForEach(marks.indices, id: \.self) { row in
        ForEach([false, true], id: \.self) { reversed in
          LoopReaderBar {
            LoopReaderAction("list", "Contents", "contents", action: {})
            ReaderDockSeek(position: 0.33, marks: marks[row], percent: "33%", label: "225 / 684", reversed: reversed,
                           accessibilityValue: "", onPreview: { _ in }, onSeek: { _ in }, onStep: { _ in })
          }
        }
      }
    }.padding(14)
    try capture(dock, "chapter-ticks")
  }

  @Test func linkedFootnote() throws {
    let note = EpubFootnoteContent(body: "12. A short footnote from the book.", endnoteLink: .init(href: "notes.xhtml#n12"))
    try capture(EpubFootnoteCard(footnote: note, type: .init(fontFamily: .Serif, fontSize: 1.25, lineHeight: 1.5),
                                 fontsDirectory: nil, onDismiss: {}, onGoToNote: { _ in }), "note")
  }

  @Test func findingPageAndMissingReader() throws {
    let item = ReadableItem(id: "book", sourceType: .LOCAL, libraryId: "test", title: "Field Notes", format: .EPUB)
    let fixtures: [(String, ReaderOpenStatus)] = [
      ("opening", .Opening(.FindingPage)), ("unsupported", .Failed(.Unsupported(.EPUB))),
    ]
    for (name, status) in fixtures {
      let state = ReaderOpeningState(initialStatus: status)
      try capture(ReaderOpeningLayer(state: state, item: item, downloadAgain: nil, onChooseFile: {}, onBack: {}), name)
    }
  }

  @Test func readerFailures() throws {
    let fixtures: [(String, SourceType, FormatType, ReaderOpenFailure)] = [
      ("lost", .LOCAL, .PDF, .LocalFileGone),
      ("locked", .LOCAL, .PDF, .PdfUnreadable),
      ("nopages", .LOCAL, .CBZ, .NoComicPages),
      ("broken", .KAVITA, .EPUB, .DownloadGone),
      ("timeout", .KAVITA, .EPUB, .ServerUnreachable(.KAVITA)),
      ("signedout", .GRIMMORY, .EPUB, .ServerNotConnected(.GRIMMORY)),
    ]
    for (name, source, format, failure) in fixtures {
      let state = ReaderOpeningState(initialStatus: .Failed(failure))
      state.retry = {}
      let item = ReadableItem(id: name, sourceType: source, libraryId: "test", title: "Field Notes", format: format)
      let replacement = ReaderDownloadAgain(isDownloaded: { _ in true }, start: { _ in false })
      try capture(ReaderOpeningLayer(state: state, item: item, downloadAgain: name == "broken" ? replacement : nil,
                                     onChooseFile: {}, onReconnect: {}, onBack: {}), name)
    }
  }

  @Test func recoveryAtExpandedWidthAndLargeType() throws {
    let item = ReadableItem(id: "book", sourceType: .GRIMMORY, libraryId: "test", title: "Field Notes", format: .EPUB)
    let state = ReaderOpeningState(initialStatus: .Failed(.ServerNotConnected(.GRIMMORY)))
    state.retry = {}
    let layer = ReaderOpeningLayer(state: state, item: item, cover: { _ in AnyView(DesignTokens.graphite.colors.primary.color) },
                                   onReconnect: {}, onBack: {})
    try capture(layer, "signedout-wide", size: CGSize(width: 840, height: 640))
    try capture(layer.dynamicTypeSize(.accessibility2), "signedout-large")
  }

  private func capture(_ view: some View, _ name: String, size: CGSize = CGSize(width: 393, height: 640)) throws {
    let content = view.frame(width: size.width, height: size.height, alignment: .top)
      .appTheme(DesignTokens.graphite).background(DesignTokens.graphite.colors.background.color)
    let host = NSHostingView(rootView: content)
    let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless,
                          backing: .buffered, defer: false)
    window.contentView = host
    defer { window.orderOut(nil); window.contentView = nil }
    window.orderFront(nil)
    host.layoutSubtreeIfNeeded()
    #expect(host.bounds.size == size)
    let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: bitmap)
    let image = try #require(bitmap.representation(using: .png, properties: [:]))
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent(".build/loop-reader-renders")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try image.write(to: folder.appendingPathComponent(name + ".png"))
  }
}
#endif
