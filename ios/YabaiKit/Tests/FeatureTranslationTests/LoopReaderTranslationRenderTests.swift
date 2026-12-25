#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI

@testable import FeatureTranslation

@MainActor @Suite(.serialized) struct LoopReaderTranslationRenderTests {
  @Test func selectionAndTranslation() throws {
    let setup = TestSetup()
    defer { setup.scope.cancel() }
    let owner = ReaderTranslationOverlayState(session: setup.session, service: setup.service)
    let selection = ReaderTextSelection(
      text: "harbour", before: "The ", after: " was quiet.", bookLanguage: "en",
      bounds: CGRect(x: 120, y: 205, width: 75, height: 20))
    let done = TranslationPhase.Done(translation: "port", sentence: "Le port était calme.")
    let fixtures: [(String, TranslationPhase)] = [
      ("translate", done), ("full", done),
      ("fallback", .Done(translation: "port", sentence: "Le port était calme.", fallback: .LimitReached)),
      ("model", .NeedsDownload(["fr"])), ("transfail", .Failed(.Download)),
    ]
    for (name, phase) in fixtures {
      owner.receive(.init(selection: selection, from: "en", to: "fr", phase: phase))
      if name != "translate" { owner.openFull() }
      let panel = try #require(owner.panel)
      #expect(panel.asCard == (name == "translate"))
      #expect(panel.source == selection.text)
      if name == "fallback" { #expect(panel.caption != nil) }
      let view = TranslationSurface(
        owner: owner, panel: panel, size: CGSize(width: 393, height: 852), origin: .zero)
      try capture(view.environment(\._accessibilityReduceMotion, true), name)
    }
  }

  @Test func targetLanguages() throws {
    let menu = TranslationLanguageMenuState(
      .init(loaded: true, supported: ["en", "fr", "it", "de", "ja"], downloaded: ["en", "fr"]))
    menu.show(.into)
    #expect(menu.installed.count == 2 && menu.available.count == 3)
    let sheet = AppSheetLayout(
      title: "Choose language", subtitle: TranslationCopy.TranslateInto, scrollsContent: false
    ) {
      TranslationLanguageList(menu: menu, selected: "fr", onPick: { _ in })
    }
    try capture(sheet.environment(\.loopSheet, true), "language")
  }

  private func capture(_ view: some View, _ name: String) throws {
    let size = CGSize(width: 393, height: 852)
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
      .deletingLastPathComponent().appendingPathComponent(".build/review60-readers")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try image.write(to: folder.appendingPathComponent(name + ".png"))
  }
}
#endif
