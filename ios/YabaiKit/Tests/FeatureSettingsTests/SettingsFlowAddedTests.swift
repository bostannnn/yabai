import CoreModel
import Foundation
import SwiftUI
import Synchronization
import Testing
import YabaiUI

@testable import FeatureSettings

@MainActor struct SettingsFlowAddedTests {
  @Test func staleFilterMenusRespectSourceAndOrder() throws {
    var changes = 0
    let owner = FilterChipsOwner(panels: [:]) { _, _ in changes += 1 }
    let first = try #require(owner.order.first)
    let down = try #require(owner.moves(for: first).first)
    #expect(down.title == "Move down")
    down.action()
    #expect(owner.order[1] == first)
    let up = try #require(owner.moves(for: first).first)
    up.action()
    up.action()
    #expect(changes == 2)
    let other = try #require(SourceType.allCases.first { $0 != owner.source })
    owner.select(other, panels: [:])
    down.action()
    #expect(changes == 2)
  }

  @Test func readerReconnectClosesAndSyncsOnceOrRestoresOnBack() {
    var entry = screenServer(stored: true)
    entry.lastSyncedAtEpochMillis = 1_700_000_000_000
    let calls = Mutex<[String]>([])
    var answer: SignInCompletion?
    entry.actions.onConnect = { answer = $0 }
    entry.actions.onCancelConnect = { calls.withLock { $0.append("restore") } }
    entry.actions.onSync = { calls.withLock { $0.append("sync") } }
    let owner = SourceStartOwner(initialServer: .KAVITA)
    func close() { calls.withLock { $0.append("close") } }
    owner.back(entry: entry, mode: .reconnect, close: close)
    #expect(calls.withLock { $0 } == ["restore", "close"])
    owner.signIn(entry, mode: .reconnect, close: close) { _ in Issue.record("Reordered a saved server") }
    answer?(true)
    answer?(true)
    #expect(calls.withLock { $0 } == ["restore", "close", "close", "sync"])
  }

  @Test func cancelledAttemptDoesNotStartFirstSync() {
    var entry = screenServer()
    entry.connection.password = "fixture"
    let calls = Mutex<[String]>([])
    var reply: SignInCompletion?
    entry.actions.onConnect = { reply = $0; calls.withLock { $0.append("connect") } }
    entry.actions.onCancelConnect = { calls.withLock { $0.append("cancel") } }
    entry.actions.onSync = { calls.withLock { $0.append("sync") } }
    let owner = SourceStartOwner(initialServer: .KAVITA)
    owner.signIn(entry) { _ in Issue.record("Unexpected first sync after Cancel") }
    owner.cancelSignIn(entry)
    owner.cancelSignIn(entry)
    entry.connection.hasStoredSession = true
    reply?(true)
    #expect(calls.withLock { $0 } == ["connect", "cancel"])
    #expect(owner.connectPage(entry, servers: [entry]).retry == "Sync now")
  }

  @Test("added: the open pages are one list, and closing one, or all from the Back menu, undoes what it opened")
  func openPages() {
    var entry = screenServer(stored: true)
    let cancels = Mutex(0)
    entry.actions.onCancelConnect = { cancels.withLock { $0 += 1 } }
    let owner = SourceStartOwner()
    func back() { owner.back(close: { Issue.record("Closed the flow") }) }
    #expect(owner.steps.isEmpty)
    owner.select(.KAVITA, servers: [entry], importFile: {}, presentPicker: false)
    #expect(owner.steps == [.server])
    owner.editDetails()
    #expect(owner.steps == [.server, .reconnect])
    owner.keep([.server], entry: entry, back: back)
    #expect(owner.steps == [.server] && cancels.withLock { $0 } == 1)
    owner.editDetails()
    owner.keep([], entry: entry, back: back)
    #expect(owner.steps.isEmpty && owner.page == nil && cancels.withLock { $0 } == 2)

    // Opened for one server, its page is the first one.
    let direct = SourceStartOwner(initialServer: .KAVITA)
    #expect(direct.steps.isEmpty)
    direct.editDetails()
    #expect(direct.steps == [.reconnect])
    direct.keep([], entry: entry, back: back)
    #expect(direct.steps.isEmpty && direct.page == .KAVITA && cancels.withLock { $0 } == 3)
  }

  @Test("added: details edited over a saved server reconnect before the first sync, and leaving restores them")
  func pendingEditor() {
    var entry = screenServer(stored: true)
    let calls = Mutex<[String]>([])
    var reply: SignInCompletion?
    entry.actions.onConnect = { reply = $0; calls.withLock { $0.append("connect") } }
    entry.actions.onCancelConnect = { calls.withLock { $0.append("cancel") } }
    entry.actions.onSync = { calls.withLock { $0.append("sync") } }
    let owner = SourceStartOwner(initialServer: .KAVITA)
    func submit() { owner.signIn(entry) { _ in calls.withLock { $0.append("connected") } } }

    owner.editDetails()
    owner.closeEditor(entry)
    owner.closeEditor(entry)
    #expect(!owner.editingDetails && calls.withLock { $0 } == ["cancel"])

    owner.editDetails()
    submit()
    // The app starts the sign-in a moment later: until then the saved session is not an answer.
    #expect(owner.signingIn && calls.withLock { $0 } == ["cancel", "connect"])
    entry.connection.hasStoredSession = false
    entry.connection.isError = true
    reply?(false)
    #expect(owner.editingDetails && !owner.signingIn)
    entry.connection.isError = false
    entry.connection.hasStoredSession = true
    owner.receive([entry])
    #expect(owner.editingDetails && calls.withLock { $0 } == ["cancel", "connect"])
    submit()
    reply?(true)
    reply?(true)
    #expect(!owner.editingDetails && !owner.signingIn)
    #expect(calls.withLock { $0 } == ["cancel", "connect", "connect", "connected", "sync"])
  }

  @Test("added: empty, waiting, failed and gone upload sections")
  func uploads() {
    #expect(SyncPagePresentation(.init()).uploaded)
    let group = SyncSettingsSourceGroup(
      sourceLabel: "Kavita", stateLabel: "Failed",
      queuedCount: 6, failedCount: 1, lastError: "Connection refused",
      items: (1...7).map {
        .init(
          title: "Chapter \($0)", artifactLabel: "Progress",
          stateLabel: $0 == 1 ? "Failed" : "Waiting", itemId: "book-\($0)")
      }, sourceType: .KAVITA)
    let waiting = SyncPagePresentation(
      .init(
        pendingCount: 1, queuedCount: 1,
        waitingSinceLabel: "21 Oct", lastAttemptLabel: "today at 09:12"))
    #expect(waiting.pill == "1 waiting since 21 Oct")
    #expect(waiting.timing == "Since 21 Oct · Last tried today at 09:12")
    #expect(SyncPagePresentation(.init(pendingCount: 1)).timing == nil)
    let gone = SyncSettingsGoneItem(
      bookKey: "g1", title: "Long night", sourceLabel: "Grimmory", artifactLabel: "Progress")
    let mixed = SyncPagePresentation(
      .init(
        pendingCount: 7, queuedCount: 6, failedCount: 1,
        sourceGroups: [group], goneItems: [gone]),
      catalog: ["book-2", "book-7", "elsewhere"].map {
        ReadableItem(id: $0, sourceType: .KAVITA, libraryId: "l", title: "Chapter", format: .CBZ)
      })
    #expect(mixed.pill == "1 failed, 6 waiting")
    #expect(mixed.books.count == 1 && mixed.books["book-2"] != nil)
    #expect(mixed.groups[0].rows.count == 6 && mixed.groups[0].hidden == 1)
    #expect(mixed.groups[0].rows[0].failed && !mixed.groups[0].rows[1].failed)
    #expect(mixed.groups[0].problem?.text == "Can't reach Kavita. Uploads wait here until it answers.")
    #expect(mixed.groups[0].problem?.details == "Connection refused")
    #expect(mixed.gone.first?.line == "Grimmory · Progress")
    var kept = 0
    let goneOnly = SyncPagePresentation(.init(goneItems: [gone]), keep: { kept += 1 })
    goneOnly.keep?()
    #expect(kept == 1 && goneOnly.retry == nil)
    #expect(waiting.keep == nil && waiting.retry != nil)
    #expect(!goneOnly.uploaded && goneOnly.pill == nil && goneOnly.gone.count == 1)
  }

  @Test("added: filter tab order, consecutive drag moves, hide, show, last switch and reset")
  func filters() {
    let list: [LibraryFilterPanel] = [.Library, .Pages, .Series]
    let panels: FilterChipsOwner.Panels = [.KAVITA: list]
    var changes: [(SourceType, [LibraryFilterPanel])] = []
    let owner = FilterChipsOwner(panels: panels) { changes.append(($0, $1)) }
    #expect(FilterChipsOwner.tabs([.LOCAL]) == [.LOCAL, .KAVITA, .GRIMMORY])
    #expect(owner.source == .KAVITA && owner.canReset)
    let drag = owner.reorder
    drag.onMove(0, 1)
    drag.onMove(1, 2)
    #expect(changes.map(\.1) == [[.Pages, .Library, .Series], [.Pages, .Series, .Library]])
    owner.toggle(.Series)
    #expect(changes.last?.1 == [.Pages, .Library])
    owner.receive([.KAVITA: [.Pages]])
    owner.toggle(.Pages)
    #expect(changes.count == 3)
    owner.toggle(.Library)
    #expect(changes.last?.1 == [.Pages, .Library])
    owner.reset()
    #expect(changes.last?.1 == defaultVisibleLibraryFilterPanels(.KAVITA))
    owner.select(.LOCAL, panels: panels)
    #expect(owner.reorder !== drag && !owner.canReset)
    drag.onMove(0, 1)
    #expect(changes.count == 5)
    owner.toggle(.Pages)
    #expect(changes.last?.0 == .LOCAL)
  }

  @Test(
    "added: bundled iPhone components link to the original full texts and missing notices fall back"
  )
  func notices() async throws {
    let owner = NoticesOwner()
    await owner.load(name: "Manrope")
    let notices = try #require(owner.notices)
    #expect(
      notices.components.map(\.name) == [
        "Manrope", "GRDB.swift",
        "Readium Swift Toolkit", "ZIPFoundation", "Unrar.swift", "CryptoSwift", "DifferenceKit",
        "Fuzi", "SwiftSoup", "Zip",
      ])
    #expect(notices.components.allSatisfy { $0.includesFullText })
    for component in notices.components {
      let blocks = NoticesOwner.notice(component.name, in: notices)
      #expect(blocks.suffix(notices.fullText.count).elementsEqual(notices.fullText))
      #expect(notices.fullText.contains(.heading(component.name)))
    }
    #expect(notices.fullText.contains(.heading("UnRAR")))
    #expect(notices.fullText.contains(.heading("AccessibleDfA")))
    #expect(notices.fullText.contains(.heading("iA Writer Duospace")))
    #expect(notices.fullText.contains(.heading("MiniZip")))
    #expect(
      notices.fullText.contains(where: {
        if case .paragraph(let value) = $0 {
          return value.range(of: "Apache License", options: .literal) != nil
        }
        return false
      }))
    #expect(owner.blocks.first == .paragraph(notices.components[0].paragraphs[0]))
    await owner.load(name: "Manrope", asset: "absent.md")
    #expect(owner.notices?.components.isEmpty == true)
    #expect(owner.blocks == [.paragraph("This notice is not bundled in this build.")])
  }

  @Test("added: Files passes the original URL once and ignores failure and cancellation")
  func picker() {
    @Bindable var files = FilesImportState()
    let url = URL(fileURLWithPath: "/books/Book 1.cbz")
    var picked = [URL]()
    files.present()
    #expect(files.isPresented)
    FilesImportState.finish(.success([url, url]), isPresented: $files.isPresented) {
      picked.append($0)
    }
    #expect(!files.isPresented)
    files.present()
    FilesImportState.finish(.failure(CancellationError()), isPresented: $files.isPresented) {
      picked.append($0)
    }
    FilesImportState.finish(.failure(SettingsTestError.failure), isPresented: $files.isPresented) {
      picked.append($0)
    }
    FilesImportState.finish(.success([]), isPresented: $files.isPresented) { picked.append($0) }
    #expect(!files.isPresented && picked == [url])
  }

  @Test func filesReportsProviderFailureOnceAndKeepsCancellationSilent() {
    @Bindable var files = FilesImportState()
    var failures = 0
    var selections = 0
    let errors: [Error] = [
      CancellationError(), CocoaError(.userCancelled), URLError(.cancelled), CocoaError(.fileReadNoPermission)
    ]
    for error in errors {
      files.present()
      FilesImportState.finish(
        .failure(error), isPresented: $files.isPresented, onFailure: { _ in failures += 1 },
        onPick: { _ in selections += 1 })
      #expect(!files.isPresented)
    }
    #expect(failures == 1 && selections == 0)
  }

  @Test func addedFirstLaunchChoiceLabelsAndImmediateKavitaDestination() throws {
    let servers = [screenServer(), screenServer(.GRIMMORY)]
    let owner = SourceStartOwner()
    owner.receive(servers)
    #expect(owner.choices.map(\.buttonLabel) == [
      "Kavita, Manga, comics and books from a Kavita server",
      "Grimmory, Books from a Grimmory server",
      "Files on this device, Import EPUB, PDF, CBZ or CBR files",
    ])
    let first = try #require(owner.choices.first)
    owner.select(first.source, servers: servers, importFile: { Issue.record("Unexpected import") },
                 presentPicker: true)
    #expect(owner.page == .KAVITA)
    #expect(owner.model?.title == "Connect Kavita")
    #expect(owner.model?.sync == nil && !owner.signingIn && !owner.files.isPresented)
    owner.back { Issue.record("Unexpected close") }
    owner.select(.GRIMMORY, servers: servers, importFile: {}, presentPicker: false)
    #expect(owner.model?.title == "Connect Grimmory")
  }

  @Test func addSourceCanResumeOnlyAnIdleFirstSync() {
    let owner = SourceStartOwner()
    var pending = screenServer(stored: true)
    owner.receive([pending])
    #expect(owner.choices.map(\.source) == [.LOCAL])
    owner.receive([pending], mode: .addSource)
    #expect(owner.choices.first?.buttonLabel == "Kavita, Finish first sync")
    owner.select(.KAVITA, servers: [pending], importFile: {}, presentPicker: false)
    #expect(owner.model?.sync?.title == "Your first sync")
    #expect(owner.model?.retry == "Sync now")
    #expect(!owner.signingIn)
    pending.connection.isConnecting = true
    owner.receive([pending], mode: .addSource)
    #expect(owner.choices.map(\.source) == [.LOCAL])
    pending.connection.isConnecting = false
    pending.lastSyncedAtEpochMillis = 123
    owner.receive([pending], mode: .addSource)
    #expect(owner.choices.map(\.source) == [.LOCAL])
  }

  @Test("added: first launch, unconnected choices, Not now, Back and direct Connect")
  func choices() {
    let servers = [screenServer(.GRIMMORY), screenServer(stored: true)]
    let choices = SourceStartOwner.choices(servers)
    #expect(choices.map(\.title) == ["Grimmory", "Files on this device"])
    #expect(
      choices.map(\.supporting) == [
        "Books from a Grimmory server", "Import EPUB, PDF, CBZ or CBR files",
      ])
    let owner = SourceStartOwner()
    var closes = 0
    #expect(!owner.showsBack(.firstLaunch) && owner.showsBack(.addSource))
    var imports = 0
    owner.select(.LOCAL, servers: servers, importFile: { imports += 1 }, presentPicker: true)
    #expect(owner.files.isPresented && owner.page == nil && imports == 1)
    owner.select(.GRIMMORY, servers: servers, importFile: {}, presentPicker: false)
    #expect(owner.page == .GRIMMORY)
    let page = owner.connectPage(servers[0], servers: servers)
    #expect(page.title == "Connect Grimmory" && page.sync == nil)
    #expect(page.form.fields == [.server, .backup, .username, .password])
    owner.back { closes += 1 }
    #expect(owner.page == nil && closes == 0)
    SourceStartOwner.notNow(.firstLaunch, close: { closes += 1 })?()
    #expect(SourceStartOwner.notNow(.addSource, close: {}) == nil)
    let direct = SourceStartOwner(initialServer: .KAVITA)
    direct.back { closes += 1 }
    #expect(closes == 2)
  }

  @Test(
    "added: first sync starts once after sign-in, never for a restored session, and library opens during sync"
  )
  func connect() {
    var entry = screenServer()
    entry.connection.password = "example"
    let calls = Mutex<[String]>([])
    var reply: SignInCompletion?
    entry.actions.onConnect = { reply = $0; calls.withLock { $0.append("connect") } }
    entry.actions.onSync = { calls.withLock { $0.append("sync") } }
    let owner = SourceStartOwner()
    owner.select(.KAVITA, servers: [entry], importFile: {}, presentPicker: false)
    owner.signIn(entry) { source in calls.withLock { $0.append(source.displayName()) } }
    entry.connection.hasStoredSession = true
    entry.connection.isConnecting = true
    entry.connection.activeAction = .connect
    #expect(owner.signingIn)
    entry.connection.isConnecting = false
    func page() -> ConnectPresentation {
      owner.connectPage(entry, servers: [entry, screenServer(.GRIMMORY)])
    }
    #expect(page().sync?.running == true)
    reply?(true)
    reply?(true)
    #expect(calls.withLock { $0 } == ["connect", "Kavita", "sync"])
    #expect(!owner.signingIn && page().retry == "Sync now")
    entry.connection.activeAction = .sync
    entry.connection.isConnecting = true
    entry.connection.syncProgressLabel = "Saving"
    #expect(page().sync?.detail == "Saving" && page().canConnectAnother)
    var opened: SourceType?
    owner.openLibrary { opened = $0 }
    #expect(opened == .KAVITA)
    entry.connection.isConnecting = false
    entry.connection.isError = true
    entry.connection.message = "Timeout"
    #expect(page().sync?.failed == true && page().retry == "Try again")
    entry.lastSyncedAtEpochMillis = 1_700_000_000_000
    #expect(page().sync?.warning == true && page().retry == nil)
    entry.connection.isError = false
    #expect(page().sync?.title == "Your library is here")
    owner.connectAnother()
    #expect(owner.page == nil)
    owner.select(.KAVITA, servers: [entry], importFile: {}, presentPicker: false)
    reply?(true)
    #expect(calls.withLock { $0.count } == 3)
  }
}
