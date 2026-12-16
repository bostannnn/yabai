#if os(macOS)
import AppKit
import SwiftUI
import Testing
import YabaiUI

@testable import FeatureSettings

@MainActor
struct LoopNoticesTests {
  @Test func bundledNotices() async throws {
    let owner = NoticesOwner()
    await owner.load(name: "Manrope")
    let notices = try #require(owner.notices)
    #expect(notices.components.contains { $0.name == "Manrope" })
    #expect(owner.blocks.count > 5)
    try await mount(
      VStack {
        AppPanelHeader("Open-source licenses", onBack: {})
        ScrollView { LicensesSettingsPage(open: { _ in }) }
      }, "licenses")
    try await mount(
      VStack {
        AppPanelHeader("Manrope", onBack: {})
        ScrollView { LicenseNoticePage(name: "Manrope") }
      }, "notice")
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
    try await Task.sleep(for: .milliseconds(300))
    host.layoutSubtreeIfNeeded()
    let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: image)
    let data = try #require(image.representation(using: .png, properties: [:]))
    #expect(image.pixelsWide >= 393 && image.pixelsHigh >= 852)
    let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/review60-journal")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try data.write(to: directory.appendingPathComponent(name + ".png"))
  }
}
#endif
