#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI

@testable import FeatureTranslation

@MainActor
struct LoopTranslationTests {
  @Test func translationSettingsAndKey() async throws {
    let http = deepLFixture(status: 403)
    let keys = MemoryKeys(nil)
    let setup = TestSetup(
      engine: FakeEngine(["en", "ru"]), client: .init(httpClient: http.session), keys: keys)
    defer { setup.scope.cancel() }
    setup.service.start()
    try await eventually { setup.service.state.value.ready }
    let owner = TranslationSettingsState(service: setup.service)
    try await mount(
      VStack {
        AppPanelHeader("Translation", onBack: {})
        TranslationSettingsContent(service: setup.service)
      }.padding(AppLayout.gutter), "translation")
    try await mount(
      VStack {
        AppPanelHeader("Device languages", onClose: {})
        ScrollView { DeviceLanguagesContent(state: owner) }
      }.padding(AppLayout.gutter), "languages")
    owner.pick(.DeepL)
    let dialog = try #require(owner.dialog)
    dialog.edit("invalid-input")
    try await mount(
      DeepLKeyDialog(state: dialog, onDismissRequest: { Issue.record("Rejected key dismissed") })
        .padding(AppLayout.dialogInset), "key", validation: dialog)
    #expect(http.requests.count == 1)
    #expect(!dialog.hasKey && !dialog.checking)
    dialog.edit(dialog.key)
    #expect(dialog.problem == .validation(.KeyRefused))
    dialog.edit("changed-input")
    #expect(dialog.problem == nil)
  }

  private func mount<V: View>(
    _ view: V, _ name: String, validation: DeepLKeyDialogState? = nil
  ) async throws {
    let frame = CGRect(x: 0, y: 0, width: 393, height: 852)
    let content = view.frame(
      width: frame.width, height: frame.height, alignment: validation == nil ? .top : .center)
      .background(DesignTokens.graphite.colors.background.color)
      .appTheme(DesignTokens.graphite).environment(\._accessibilityReduceMotion, true)
    let host = NSHostingView(rootView: content)
    let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    window.orderFront(nil)
    defer { window.orderOut(nil); window.contentView = nil }
    let initial = try await capture(host, name)
    if let dialog = validation {
      dialog.beginCheck()
      try await waitForScreen { !dialog.checking }
      let rejected = try await capture(host, "badkey")
      #expect(dialog.problem == .validation(.KeyRefused))
      #expect(!initial.elementsEqual(rejected))
    }
  }

  private func capture(_ host: NSView, _ name: String) async throws -> Data {
    host.layoutSubtreeIfNeeded()
    try await Task.sleep(for: .milliseconds(100))
    host.layoutSubtreeIfNeeded()
    let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: image)
    let data = try #require(image.representation(using: .png, properties: [:]))
    #expect(image.pixelsWide >= 393 && image.pixelsHigh >= 852)
    let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/slice57-renders")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try data.write(to: directory.appendingPathComponent(name + ".png"))
    return data
  }
}
#endif
