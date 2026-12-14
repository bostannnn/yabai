import CoreModel
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers
import YabaiUI

@testable import FeatureSettings

#if os(macOS)
  import AppKit
#endif

@MainActor struct SettingsRendersAddedTests {
  @Test("added: 393-point production Settings and first-launch content")
  func phoneRenders() throws {
    var server = screenServer(stored: true, fast: {})
    server.connection.coverPreload = .init(failedItems: [
      .init(title: "The Long Eclipse", variant: "Small", reason: "Offline")
    ])
    let servers = [server, screenServer(.GRIMMORY)]
    try render("hub", minHeight: 650) {
      SettingsHub(
        themeMode: .paper, sources: servers, sourceOrder: SourceType.allCases,
        panels: [:], sync: .init(), tags: "12 tags", version: "1.2.3", service: nil, open: { _ in })
    }
    try render("server", minHeight: 500) {
      SourceSettingsPage(entry: server, onDirection: { _, _ in }, onMode: { _, _ in })
    }
    try render("sign-in", minHeight: 400) {
      SourceSettingsPage(entry: screenServer(), onDirection: { _, _ in }, onMode: { _, _ in })
    }
    try render("launch", minHeight: 440) {
      SourceStartChoices(
        mode: .firstLaunch,
        choices: SourceStartOwner.choices([screenServer(), screenServer(.GRIMMORY)]),
        select: { _ in }, close: {})
    }
    try render("connect", minHeight: 390) {
      SourceConnectPage(
        model: .init(entry: servers[1], starting: false, canConnectAnother: false),
        entry: servers[1], signIn: {}, open: {}, another: {})
    }
    try render("connected", minHeight: 230) {
      SourceConnectPage(
        model: .init(entry: server, starting: true, canConnectAnother: true),
        entry: server, signIn: {}, open: {}, another: {})
    }
    try render("uploads", minHeight: 360) {
      SyncStatusSettingsPage(
        state: .init(
          pendingCount: 2, queuedCount: 1, failedCount: 1,
          sourceGroups: [
            .init(
              sourceLabel: "Kavita", stateLabel: "Failed", queuedCount: 1,
              failedCount: 1, lastError: "Offline",
              items: [
                .init(title: "Sunrise", artifactLabel: "Reading session", stateLabel: "Failed"),
                .init(title: "Nightfall", artifactLabel: "Progress", stateLabel: "Waiting"),
              ])
          ],
          lastAttemptLabel: "today at 09:12",
          goneItems: [
            .init(
              bookKey: "g1", title: "Long night", sourceLabel: "Grimmory", artifactLabel: "Progress"
            )
          ]),
        retry: {}, keep: {})
    }
    try render("theme", minHeight: 600) {
      ThemeSettingsPage(mode: .paper, onSelected: { _ in })
    }
  }

  private func render<V: View>(_ name: String, minHeight: Int, @ViewBuilder content: () -> V) throws
  {
    // ImageRenderer cannot render the native scroll or navigation hosts.
    let screen = AppBackground {
      VStack(alignment: .leading, spacing: AppLayout.sectionGap) { content() }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, AppLayout.gutter)
        .padding(.top, AppLayout.contentTop).padding(.bottom, AppLayout.contentBottom)
    }.frame(width: 393).fixedSize(horizontal: false, vertical: true).appTheme(DesignTokens.paper)
    let renderer = ImageRenderer(content: screen)
    renderer.scale = 1
    let image = try #require(renderer.cgImage)
    #expect(image.width == 393 && image.height >= minHeight, "\(name) height \(image.height)")
    let pixels = try #require(image.dataProvider?.data)
    let data = try #require(CFDataGetBytePtr(pixels))
    #expect(Set(stride(from: 0, to: CFDataGetLength(pixels), by: 4).map { data[$0] }).count > 20)
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent(".build/slice60-renders")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let target = try #require(
      CGImageDestinationCreateWithURL(
        folder.appendingPathComponent(name + ".png") as CFURL, UTType.png.identifier as CFString, 1,
        nil))
    CGImageDestinationAddImage(target, image, nil)
    #expect(CGImageDestinationFinalize(target))
    #if os(macOS)
      // AppKit draws the live field values that ImageRenderer replaces with placeholders.
      if name == "sign-in" || name == "connect" {
        let host = NSHostingView(rootView: screen)
        host.frame = CGRect(x: 0, y: 0, width: 393, height: CGFloat(image.height))
        host.layoutSubtreeIfNeeded()
        let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let png = try #require(bitmap.representation(using: .png, properties: [:]))
        try png.write(to: folder.appendingPathComponent(name + "-native.png"))
      }
    #endif
  }
}
