import CoreModel
import SwiftUI
import Testing
import YabaiUI

@testable import FeatureSettings

#if os(macOS)
  import AppKit
#endif

@MainActor struct SettingsFixRound1Tests {
  #if os(macOS)
    @Test func filterCallbackReplacementDuringDrag() throws {
      let panels: FilterChipsOwner.Panels = [.KAVITA: [.Library, .Pages, .Series]]
      var old = 0
      var edits: [[LibraryFilterPanel]] = []
      let page = FilterChipsSettingsPage(sourceOrder: [], panels: panels) { _, _ in old += 1 }
      // Keep the original state object so a replacement that discards the drag also fails.
      let state = try #require(
        Mirror(reflecting: page).descendant("input", "_owner") as? State<FilterChipsOwner>)
      let owner = state.wrappedValue
      let host = NSHostingView(rootView: page)
      host.frame = CGRect(x: 0, y: 0, width: 393, height: 900)
      host.layoutSubtreeIfNeeded()
      let drag = owner.reorder
      drag.onMove(0, 1)
      host.rootView = FilterChipsSettingsPage(sourceOrder: [], panels: panels) { source, order in
        #expect(source == .KAVITA)
        edits.append(order)
      }
      host.layoutSubtreeIfNeeded()
      drag.onMove(1, 2)
      owner.toggle(.Series)
      let hidden = try #require(owner.hidden.first)
      owner.toggle(hidden)
      owner.reset()
      #expect(old == 1)
      #expect(
        edits == [
          [.Pages, .Series, .Library], [.Pages, .Library], [.Pages, .Series, .Library, hidden],
          defaultVisibleLibraryFilterPanels(.KAVITA),
        ])
    }

    @Test func mountedStartFlowUpdatesOnOwnerAndHostChanges() async throws {
      let owner = SourceStartOwner()
      var entry = screenServer()
      entry.connection.password = "pass"
      var connected: [SourceType] = []
      func flow(_ entry: SourceSettingsEntry) -> SourceStartFlow {
        SourceStartFlow(
          mode: .firstLaunch, servers: [entry], onImportFile: {},
          onServerConnected: { connected.append($0) }, onOpenLibrary: { _ in },
          onClose: {}, owner: owner)
      }
      let host = NSHostingView(rootView: flow(entry))
      host.frame = CGRect(x: 0, y: 0, width: 393, height: 900)
      func settle(until ready: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(2)
        repeat {
          host.layoutSubtreeIfNeeded()
          if ready() { return }
          try await Task.sleep(for: .milliseconds(10))
        } while ContinuousClock.now < deadline
      }
      try await settle { !owner.choices.isEmpty }
      #expect(owner.choices.map(\.source) == [.KAVITA, .LOCAL])
      owner.select(.KAVITA, servers: [entry], importFile: {}, presentPicker: false)
      try await settle { owner.model != nil }
      #expect(owner.model?.title == "Connect Kavita")
      var reply: SignInCompletion?
      entry.actions.onConnect = { reply = $0 }
      owner.signIn(entry) { connected.append($0) }
      reply?(true)
      entry.connection.hasStoredSession = true
      host.rootView = flow(entry)
      try await settle { owner.model?.retry != nil }
      #expect(connected == [.KAVITA])
      #expect(owner.choices.map(\.source) == [.LOCAL])
      #expect(owner.model?.retry == "Sync now")
    }
  #endif

  @Test func deviceSwitchFollowsEnclosingSchemeOnlyInSystemMode() throws {
    // Loop replaces the System cover thumbnail with a switch. Check the actual
    // Settings surface under both device appearances, including pinned themes.
    func background(_ mode: ThemeMode, _ scheme: ColorScheme) throws -> [UInt8] {
      let page = VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
        ThemeSettingsPage(mode: mode, onSelected: { _ in })
      }
      .padding(AppLayout.sectionGap)
      .frame(width: 361).fixedSize(horizontal: false, vertical: true)
      .unifiedReaderTheme(mode)
      .environment(\.colorScheme, scheme)
      let renderer = ImageRenderer(content: page)
      renderer.scale = 1
      let image = try #require(renderer.cgImage)
      let data = try #require(image.dataProvider?.data)
      let bytes = try #require(CFDataGetBytePtr(data))
      let offset = 4 * image.bytesPerRow + 4 * 4
      try #require(image.bitsPerPixel == 32 && offset + 4 <= CFDataGetLength(data))
      return Array(UnsafeBufferPointer(start: bytes + offset, count: 4))
    }
    let light = try background(.system, .light)
    let dark = try background(.system, .dark)
    #expect(light != dark)
    for scheme in [ColorScheme.light, .dark] {
      #expect(try background(.paper, scheme) == light)
      #expect(try background(.graphite, scheme) == dark)
      let groups = ThemeTileGroup.groups(selected: .paper, systemIsDark: scheme == .dark)
      let system = try #require(groups.flatMap(\.tiles).first { $0.mode == .system })
      #expect(system.preview.isDark == (scheme == .dark))
    }
  }

  @Test func hiddenPanelsSurviveReadsAndReordering() {
    let owner = FilterChipsOwner(panels: [.KAVITA: [.Library, .Series]]) { _, _ in }
    let hidden = owner.hidden
    owner.move(0, 1)
    #expect(sameStorage(hidden, owner.hidden))
    owner.receive([.KAVITA: [.Library]])
    #expect(owner.hidden.contains(.Series))
  }

  @Test func firstSyncOmitsLibraryAndJoinedRows() {
    let entry = screenServer(stored: true)
    let page = SourceStartOwner().connectPage(entry, servers: [entry])
    #expect(page.sync != nil)
    #expect(!Mirror(reflecting: page).children.contains { $0.value is SourceActionsPresentation })
  }

  @Test func fastSyncUsesProfileAndCallback() throws {
    for source in SourceType.allCases {
      let entry = screenServer(source, stored: true, fast: {})
      #expect(
        (SourceActionsPresentation(entry).fastSync != nil)
          == source.profile.showsSettingsFastSyncAction)
      #expect(SourceActionsPresentation(screenServer(source, stored: true)).fastSync == nil)
    }
    // Today's profiles happen to match a hard-coded Kavita check. Guard the policy owner too.
    let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("Sources/FeatureSettings/SourceActionRows.swift")
    let code = try String(contentsOf: file, encoding: .utf8)
    #expect(code.contains(".profile.showsSettingsFastSyncAction"))
    #expect(!code.contains(".KAVITA"))
  }

  @Test func readingDefaultsOnlyRejoinForLibraryChanges() throws {
    let owner = ReadingDefaultsOwner()
    var entry = screenServer(stored: true)
    let rows = owner.rows(for: entry)
    #expect(rows.first?.direction == .rtl && rows.first?.mode == .paged)
    entry.connection.syncProgressFraction = 0.4
    entry.actions.onFastSync = {}
    #expect(sameStorage(rows, owner.rows(for: entry)))
    #expect(SourceActionsPresentation(entry).showsDefaults)
    entry.readerModeLibraries.removeAll()
    #expect(owner.rows(for: entry).first?.mode == nil)
    entry.readingDirectionLibraries.removeAll()
    #expect(owner.rows(for: entry).isEmpty && !SourceActionsPresentation(entry).showsDefaults)
  }

  @Test func startChoicesAndConnectUseSeparateInputs() throws {
    let owner = SourceStartOwner(initialServer: .KAVITA)
    var entry = screenServer()
    var other = screenServer(.GRIMMORY)
    owner.receive([entry, other])
    let choices = owner.choices
    let fields = try #require(owner.model?.form.fields)
    entry.actions.onSync = {}
    owner.receive([entry, other])
    let rebound = try #require(owner.model?.form.fields)
    #expect(sameStorage(fields, rebound))
    entry.connection.username = "new"
    owner.receive([entry, other])
    #expect(sameStorage(choices, owner.choices))
    #expect(owner.model?.form.state.username == "new")
    other.connection.hasStoredSession = true
    owner.receive([entry, other])
    #expect(owner.model?.canConnectAnother == false)
    #expect(owner.choices.map(\.source) == [.KAVITA, .LOCAL])
  }

  @Test func themeTilesFollowSelectionAndEnclosingAppearanceOnly() {
    let owner = ThemeTilesOwner()
    owner.receive(.paper, systemIsDark: true)
    let groups = owner.groups
    owner.receive(.paper, systemIsDark: true)
    #expect(sameStorage(groups, owner.groups))
    owner.receive(.graphite, systemIsDark: true)
    #expect(owner.groups.flatMap(\.tiles).first(where: \.selected)?.mode == .graphite)
    owner.receive(.graphite, systemIsDark: false)
    #expect(owner.groups.first?.tiles.first?.preview.id == DesignTokens.paper.id)
  }

  @Test func hubKeepsGroupsAcrossProgressAndRefreshesStatusAndOrder() {
    let owner = SettingsHubState()
    var entry = screenServer(stored: true)
    func update(_ order: [SourceType]) {
      owner.receive(
        SettingsHubInput(
          themeMode: .paper, sources: [entry, screenServer(.GRIMMORY)], sourceOrder: order,
          panels: [:], sync: .init(), tags: nil, version: "1", service: nil))
    }
    update([.GRIMMORY, .KAVITA])
    let groups = owner.groups
    #expect(groups.flatMap(\.rows).first { $0.tone != nil }?.page == .source(.GRIMMORY))
    entry.connection.syncProgressFraction = 0.5
    entry.actions.onSync = {}
    update([.GRIMMORY, .KAVITA])
    #expect(sameStorage(groups, owner.groups))
    entry.connection.isConnecting = true
    entry.connection.activeAction = .sync
    update([.GRIMMORY, .KAVITA])
    #expect(
      owner.groups.flatMap(\.rows).first { $0.page == .source(.KAVITA) }?.supporting == "Syncing")
    update([.KAVITA])
    #expect(owner.groups.flatMap(\.rows).first { $0.tone != nil }?.page == .source(.KAVITA))
  }

  private func sameStorage<T>(_ a: [T], _ b: [T]) -> Bool {
    a.withUnsafeBufferPointer { left in
      b.withUnsafeBufferPointer { right in left.baseAddress == right.baseAddress }
    }
  }
}
