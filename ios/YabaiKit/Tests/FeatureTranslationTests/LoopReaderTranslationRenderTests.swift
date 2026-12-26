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

  @Test(arguments: [CGSize(width: 393, height: 759), CGSize(width: 667, height: 375)])
  func longTranslationLeavesWordVisible(_ size: CGSize) throws {
    let setup = TestSetup()
    defer { setup.scope.cancel() }
    let owner = ReaderTranslationOverlayState(session: setup.session, service: setup.service)
    let word = CGRect(x: size.width / 2 - 39, y: size.height / 2 - 10, width: 78, height: 20)
    let selection = ReaderTextSelection(text: "harbour", bookLanguage: "en", bounds: word, followsSelection: true)
    owner.receive(.init(selection: selection, from: "en", to: "fr", phase: .Done(
      translation: "port", sentence: String(repeating: "Le port était calme ce matin. ", count: 12))))
    let panel = try #require(owner.panel)
    #expect(panel.follows && panel.showProvider && panel.asCard)
    let surface = TranslationSurface(owner: owner, panel: panel, size: size, origin: .zero)
      .environment(\._accessibilityReduceMotion, true)
    // Give the graphite card a contrasting page at both 1x and 2x.
    let bitmap = try capture(surface.background(Color.white), "long-\(Int(size.width))", size: size)
    // The entire word must still have the page colour. Also require a visible card.
    func pixel(_ x: CGFloat, _ y: CGFloat) throws -> NSColor {
      try #require(bitmap.colorAt(x: Int(x * CGFloat(bitmap.pixelsWide) / size.width),
                                  y: Int(y * CGFloat(bitmap.pixelsHigh) / size.height))?.usingColorSpace(.sRGB))
    }
    func onCard(_ x: CGFloat, _ y: CGFloat) throws -> Bool {
      let color = try pixel(x, y)
      return color.redComponent < 0.5
    }
    for x in stride(from: word.minX, through: word.maxX, by: 4) {
      for y in stride(from: word.minY, through: word.maxY, by: 4) {
        #expect(try !onCard(x, y))
      }
    }
    var filled = 0
    for x in stride(from: CGFloat(10), to: size.width, by: 10) {
      for y in stride(from: CGFloat(10), to: size.height, by: 10) {
        if try onCard(x, y) { filled += 1 }
      }
    }
    #expect(filled > 300)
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

  @discardableResult private func capture(
    _ view: some View, _ name: String, size: CGSize = CGSize(width: 393, height: 852)
  ) throws -> NSBitmapImageRep {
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
    return bitmap
  }
}
#endif
