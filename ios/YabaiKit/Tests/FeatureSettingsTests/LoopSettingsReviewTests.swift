#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureSettings

@MainActor struct LoopSettingsReviewTests {
  @Test func cachedCoversAndAccount() async throws {
    var entry = screenServer(stored: true)
    entry.connection.coverPreload = .init(isRunning: true, progressFraction: 0.65, progressLabel: "13 of 20 covers")
    let active = SourceLibraryPresentation(entry)
    #expect(!active.covers.canStart && !active.covers.canClearCache)
    try await capture(AppSheetLayout(title: "Cached covers", height: .content) {
      CoverCacheDetails(model: active)
    } primaryAction: { CoverCacheActions(covers: active.covers, actions: entry.actions) }, "cache")
    entry.connection.coverPreload = .init(failedItems: [
      .init(title: "Winter Birds", variant: "Small", reason: "Timed out"),
      .init(title: "Evening", variant: "Large", reason: "Unavailable")
    ])
    let failed = SourceLibraryPresentation(entry)
    #expect(failed.covers.canRetryFailed)
    try await capture(AppSheetLayout(title: "Cached covers", height: .content) {
      CoverCacheDetails(model: failed)
    } primaryAction: { CoverCacheActions(covers: failed.covers, actions: entry.actions) }, "coverfail")
    try await capture(AppSettingsGroup(label: "Server") {
      ServerConnectionForm(model: .init(entry.connection), actions: entry.actions, connect: {})
    }.padding(AppLayout.gutter), "credentials")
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
