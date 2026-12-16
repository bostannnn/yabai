#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI

@testable import FeatureLibrary

@MainActor struct LoopEmptyRenderTests {
  @Test func catalogRecoveryStates() async throws {
    var callbacks = LibraryScreenCallbacks()
    callbacks.onImportFile = {}
    callbacks.onConnectServer = {}
    callbacks.onRetrySource = {}
    for scene in ["empty", "vacant", "disconnected", "unreachable", "none", "loading"] {
      let source: SourceType = scene == "empty" ? .LOCAL : scene == "disconnected" ? .KAVITA : .GRIMMORY
      let state = LibraryEmptyState(
        source: source, filtersActive: scene == "none", sourceUnreachable: scene == "unreachable",
        sourceNotConnected: scene == "disconnected", callbacks: callbacks, onSyncLibrary: {})
      let page = VStack {
        if scene == "loading" { LoadingLibraryState(columns: 2) } else { state }
        Spacer(minLength: .zero)
      }.padding(.horizontal, AppLayout.inset)
      try await mount(page, scene)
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
    try data.write(to: directory.appendingPathComponent("library-" + name + ".png"))
  }
}
#endif
