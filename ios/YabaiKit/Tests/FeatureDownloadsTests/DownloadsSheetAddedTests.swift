import CoreModel
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers
import YabaiUI

@testable import FeatureDownloads

@MainActor struct DownloadsSheetAddedTests {
  let now = at(2026, 10, 23, 15, 0)
  var snapshot: DownloadEntriesSnapshot {
    .init(entries: [
      testEntry(
        "batch", status: .Completed, items: ["Northern Lights", "The Subtle Knife"],
        done: ["Northern Lights", "The Subtle Knife"], completedAt: at(2026, 10, 16, 8, 10)),
      testEntry(
        "running", status: .Running, items: ["Neon Ronin", "Issue 2", "Issue 3"],
        done: ["Neon Ronin"]
      )
      .copy { $0.currentItemTitle = "Issue 2" },
      testEntry("queued", items: ["The Salt Orchard"]),
      testEntry("paused", status: .PausedConnectivity, items: ["Paper Towns"]),
      testEntry("failed", status: .Failed, items: ["The Long Eclipse"]).copy {
        $0.errorMessage = "Disk full."
      },
      testEntry(
        "stopped", status: .Canceled, items: ["Another Country"],
        completedAt: at(2026, 10, 22, 10, 12)),
      testEntry(
        "single", status: .Completed, items: ["The Glass Hotel"], done: ["The Glass Hotel"],
        completedAt: now),
    ])
  }
  private func actions(_ record: @escaping (String) -> Void) -> DownloadActions {
    .init(
      onDismiss: { record("dismiss") }, onCancel: { record("cancel " + $0) },
      onRemove: { record("remove " + $0) }, onRetry: { record("retry " + $0) },
      onClearCompleted: { record("clear") }, onReadEntry: { record("read " + $0) },
      onOpenBookPage: { record("page \($0) \($1)") })
  }

  @Test func addedSectionsSummaryButtonsAndEmptySnapshot() {
    let sheet = DownloadsSheetState()
    sheet.update(snapshot, now: now, zone: .gmt)
    #expect(sheet.counts == [.Downloading: 1, .Waiting: 2, .Failed: 1, .Finished: 3])
    #expect(sheet.summary == "1 downloading · 2 waiting · 1 couldn't download")
    let labels = sheet.elements.map { element in
      switch element {
      case .section(let section): section.title
      case .day(let label): label
      case .entry(let row): row.entry.id
      }
    }
    #expect(
      labels == [
        "Downloading", "running", "Waiting", "queued", "paused", "Couldn't download", "failed",
        "Finished", "Today", "single", "Yesterday", "stopped", "Earlier", "batch",
      ])
    let rows = sheet.elements.compactMap { element -> DownloadRowModel? in
      if case .entry(let row) = element { return row }
      return nil
    }
    #expect(
      rows.map(\.buttons) == [
        [.stop], [.cancel], [.cancel], [.retry, .remove], [.read], [.retry, .remove], [],
      ])
    #expect(rows.map(\.lineLimit) == [1, 1, 1, 3, 1, 2, 1])
    #expect(rows.first { $0.entry.id == "running" }?.progressLabel == "1 of 3 files")
    #expect(rows.first { $0.entry.id == "failed" }?.line == "Disk full")
    let stopping = DownloadRowModel(
      testEntry(status: .Canceling), now: now, itemResolver: { _ in nil })
    #expect(stopping.buttons.isEmpty && stopping.line == "Stopping after this file")
    sheet.update(.init(entries: []))
    #expect(sheet.elements.isEmpty && sheet.summary == nil)
  }

  @Test func spokenStatusKeepsProgressAndDistinguishesCanceledFromCompleted() throws {
    func status(_ id: String) throws -> String {
      let entry = try #require(snapshot.entries.first { $0.id == id })
      return DownloadRowModel(entry, now: now, zone: .gmt, itemResolver: { _ in nil }).spokenStatus
    }
    #expect(try status("running").hasSuffix("Downloading Issue 2, 1 of 3 files"))
    #expect(try status("paused") == "Waiting for Kavita")
    #expect(try status("failed") == "Couldn't download, Disk full")
    #expect(try status("single").hasPrefix("Finished, "))
    #expect(try status("stopped").hasPrefix("Stopped"))
  }

  @Test func addedCallbacksUseEntryOrSelectionAndCloseFirstIsOneShot() throws {
    let sheet = DownloadsSheetState()
    var events: [String] = []
    let callbacks = actions { events.append($0) }
    for entry in snapshot.entries {
      let row = DownloadRowModel(entry, now: now, itemResolver: { _ in nil })
      for button in row.buttons { callbacks.perform(button, entry: entry) }
      sheet.open(entry, actions: callbacks)
    }
    callbacks.onClearCompleted()
    #expect(
      events == [
        "page Northern Lights KAVITA", "cancel running", "cancel queued", "cancel paused",
        "retry failed", "remove failed", "retry stopped", "remove stopped",
        "page Another Country KAVITA", "read single", "page The Glass Hotel KAVITA", "clear",
      ])
    events = []
    let single = try #require(snapshot.entries.last)
    sheet.open(single, actions: callbacks, closeFirst: { events.append("close") })
    #expect(events == ["close"])
    sheet.dismissed(callbacks)
    sheet.dismissed(callbacks)
    #expect(events == ["close", "page The Glass Hotel KAVITA", "dismiss"])
  }

  @Test func addedRowMovesBetweenSectionsKeepingIdentityAndResolvedTitle() throws {
    let state = DownloadsSheetState()
    let entry = testEntry("entry", status: .Queued, items: ["book"])
    state.update(.init(entries: [entry]))
    let identity = try #require(state.motionIDs.last)
    state.update(
      .init(entries: [entry.copy { $0.status = .Completed }]),
      itemResolver: { testReadableItem($0, title: "From the Library") }, now: now)
    #expect(state.motionIDs.last == identity)
    guard case .entry(let row) = state.elements.last else {
      Issue.record("Missing row")
      return
    }
    #expect(row.title == "From the Library" && row.buttons == [.read])
  }

  @Test func addedDownloadsSheetRender393() async throws {
    let sheet = DownloadsSheetState()
    sheet.update(snapshot, now: now, zone: .gmt)
    let context = DownloadRowContext(
      itemResolver: { _ in nil }, coverImageUrlProvider: { _, _ in nil },
      onCoverVisible: { _, _ in })
    try await render(
      AppSheetLayout(
        title: "Downloads", subtitle: sheet.summary, height: .halfToFull, scrollsContent: false
      ) {
        DownloadsList(state: sheet, context: context, actions: actions { _ in })
      }, name: "downloads")
  }
  private func render<V: View>(_ view: V, name: String) async throws {
    let renderer = ImageRenderer(
      content: view.frame(width: 393, height: 960, alignment: .top)
        .background(DesignTokens.graphite.colors.surface.color)
        .appTheme(DesignTokens.graphite).transaction { $0.disablesAnimations = true })
    renderer.scale = 1
    _ = renderer.cgImage
    for _ in 0..<4 { await Task.yield() }
    let image = try #require(renderer.cgImage)
    #expect(image.width == 393 && image.height == 960)
    let data = try #require(image.dataProvider?.data)
    let bytes = try #require(CFDataGetBytePtr(data))
    #expect(Set(stride(from: 0, to: CFDataGetLength(data), by: 4).map { bytes[$0] }).count > 20)
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent(".build/slice57-renders")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let url = root.appendingPathComponent(name + ".png")
    let output = try #require(
      CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(output, image, nil)
    #expect(CGImageDestinationFinalize(output))
  }
}
