import CoreModel
import FeatureReaderPreferences
import FeatureTranslation
import Foundation
import SwiftUI
import Synchronization
import Testing
import YabaiUI

@testable import FeatureSettings

func screenServer(
  _ source: SourceType = .KAVITA, stored: Bool = false,
  fast: (@Sendable () -> Void)? = nil
) -> SourceSettingsEntry {
  let actions = RemoteSourceSettingsActions(
    onDisplayNameChanged: { _ in }, onBaseUrlChanged: { _ in }, onBackupBaseUrlChanged: { _ in },
    onUsernameChanged: { _ in }, onPasswordChanged: { _ in }, onConnect: { _ in }, onSync: {},
    onFastSync: fast, onPreloadCovers: {}, onRetryFailedCovers: {}, onCancelCoverPreload: {},
    onClearCoverCache: {})
  return SourceSettingsEntry(
    sourceType: source,
    connection: .init(
      source: source,
      baseUrl: "https://books.example.org/", backupBaseUrl: "https://vpn.example.org/",
      username: "reader", hasStoredSession: stored), actions: actions,
    readingDirectionLibraries: [.init(libraryId: "m", title: "Manga", direction: .rtl)],
    readerModeLibraries: [.init(libraryId: "m", title: "Manga", mode: .paged)])
}

@MainActor struct SettingsScreensAddedTests {
  private func hub(
    _ servers: [SourceSettingsEntry], tags: String? = nil,
    translation: TranslationState? = nil
  ) -> [SettingsHubGroup] {
    let order: [SourceType] = [.GRIMMORY, .KAVITA, .LOCAL]
    return SettingsHubState.groups(
      themeMode: .paper,
      sources: orderedSourceSettingsEntries(servers, sourceOrder: order), sourceOrder: order,
      panels: [.LOCAL: [.Author, .Series]], sync: .init(pendingCount: 1, failedCount: 1),
      tags: tags, version: "1.2.3", translation: translation)
  }

  @Test("added: hub groups, values, optional pages and plain Version without updates")
  func hubRows() {
    let servers = [screenServer(), screenServer(.GRIMMORY, stored: true)]
    let groups = hub(servers)
    #expect(groups.map(\.label) == ["Appearance", "Sources", "Library", "About"])
    #expect(
      groups.flatMap(\.rows).map(\.title) == [
        "Theme", "Grimmory", "Kavita",
        "Reading progress sync", "Filter chips", "Source order", "Version", "Open-source licenses",
      ])
    #expect(
      groups.flatMap(\.rows).map(\.supporting) == [
        "Paper", "Connected", "Not connected",
        "1 item waiting to upload", "14 in Grimmory, 12 in Kavita, 2 in Local",
        "Grimmory, Kavita, Local", "1.2.3", nil,
      ])
    #expect(groups[1].rows.last?.error == true)
    #expect(groups[3].rows[0].page == nil)
    #expect(groups[3].rows[1].page == .licenses)
    let translation = TranslationState(deviceLanguage: "en")
    let all = hub(servers, tags: "12 tags", translation: translation)
    #expect(all.map(\.label) == ["Appearance", "Sources", "Library", "Reading", "About"])
    #expect(all[2].rows.map(\.page) == [.filterChips, .tags, .drawerOrder])
    #expect(all[2].rows[1].supporting == "12 tags")
    #expect(all[3].rows.first?.page == .translation)
    #expect(all[3].rows.first?.supporting == translationHubSummary(state: translation))
  }

  @Test("added: hub server states, tone and busy precedence")
  func statuses() {
    for source in [SourceType.KAVITA, .GRIMMORY] {
      var entry = screenServer(source)
      func check(_ label: String, _ tone: AppStatusTone = .neutral) {
        let row = hub([entry])[1].rows[0]
        #expect(row.page == .source(source))
        #expect(row.supporting == label)
        #expect(row.tone == tone)
      }
      check("Not connected")
      entry.connection.hasStoredSession = true
      check("Connected", .good)
      entry.lastSyncedAtEpochMillis = 1_700_000_000_000
      check("Synced " + formatSettingsShortMoment(1_700_000_000_000), .good)
      entry.connectivity = .Checking
      check("Checking")
      entry.connectivity = .Offline
      check("Offline")
      entry.connection.isConnecting = true
      check("Connecting")
      entry.connection.activeAction = .sync
      check("Syncing")
    }
  }

  @Test("added: native page bindings, restoration and transition rule")
  func navigation() {
    var page: SettingsPage?
    func route() -> SettingsRoute { .init(page: page, onPageChanged: { page = $0 }) }
    route().open(.theme)
    #expect(route().presentsPage.wrappedValue && route().first == .theme)
    route().presentsPage.wrappedValue = false
    #expect(page == nil)
    route().open(.licenses)
    let notice = SettingsPage.license("Manrope")
    route().open(notice)
    #expect(route().first == .licenses && route().child == notice)
    route().presentsChild.wrappedValue = false
    #expect(page == .licenses)
    route().back()
    #expect(page == nil)
    route().open(.sourceDetail(.KAVITA, .covers))
    #expect(route().first == .source(.KAVITA) && route().child == .sourceDetail(.KAVITA, .covers))
    route().presentsChild.wrappedValue = false
    #expect(page == .source(.KAVITA) && !route().presentsChild.wrappedValue)
    page = nil
    #expect(SettingsTransition.between(nil, .theme) == .forward)
    #expect(SettingsTransition.between(.theme, nil) == .backward)
    #expect(SettingsTransition.between(.licenses, notice) == .forward)
    #expect(SettingsTransition.between(notice, .licenses) == .backward)
    #expect(SettingsTransition.between(.theme, .filterChips) == .fadeThrough)
    let destination = SettingsDestinationOwner(.theme)
    destination.receive(.filterChips, reduceMotion: true)
    destination.receive(nil, reduceMotion: true)
    #expect(destination.shown == .filterChips)
  }

  @Test("added: scroll reports only the visible page and distinct changes")
  func scroll() {
    let state = SettingsScreenState()
    var reports = [Bool]()
    func report(_ page: SettingsPage?) { state.report(page) { reports.append($0) } }
    report(nil)
    state.scroll(true, for: nil)
    report(nil)
    report(.theme)
    report(.theme)
    state.scroll(true, for: .theme)
    report(.theme)
    state.remove(.theme)
    report(nil)
    #expect(reports == [false, true, false, true])
    #expect(!state.scrolled(.theme))
  }

  @Test(
    "added: device, light and dark tiles use each generated palette, including restored legacy modes"
  )
  func tiles() {
    for dark in [true, false] {
      for mode in ThemeMode.allCases {
        let groups = ThemeTileGroup.groups(selected: mode, systemIsDark: dark)
        #expect(groups.map(\.label) == ["Device", "Dark", "Light"])
        let tiles = groups.flatMap(\.tiles)
        let current: ThemeMode = mode.followsDevice ? (dark ? .graphite : .paper) : mode
        #expect(tiles.filter(\.selected).map(\.mode) == [current])
        if mode.followsDevice {
          #expect(tiles.first { $0.mode == .paper }?.value == (dark ? "Used by day" : "In use now"))
          #expect(tiles.first { $0.mode == .graphite }?.value == (dark ? "In use now" : "Used at night"))
        }
        #expect(Set(tiles.map(\.preview.id)) == Set(DesignTokens.themes.map(\.id)))
        for tile in tiles {
          #expect(tile.preview.id.rawValue == tile.mode.designSystemID(systemIsDark: dark))
        }
      }
    }
  }

  @Test("added: the server's row, its problem and what its rows offer")
  func server() throws {
    var entry = screenServer(fast: {})
    entry.connection.message = "Connection lost"
    entry.connection.isError = true
    #expect(entry.problem == nil)
    entry.connection.hasStoredSession = true
    #expect(entry.problem == ServerProblem("Connection lost"))
    let row = ServerRowPresentation(entry)
    #expect(row.title == "books.example.org")
    #expect(row.supporting == "Connected · reader · backup vpn.example.org" && row.tone == .good)
    #expect(row.buttonLabel == "Edit account, books.example.org, Connected · reader · backup vpn.example.org")
    entry.connectivity = .Offline
    #expect(entry.problem?.text == "Can't reach Kavita. Showing what's on this device.")
    #expect(ServerRowPresentation(entry).tone == .neutral)
    let model = SourceActionsPresentation(entry)
    #expect(model.sync.title == "Sync now" && model.sync.line == "Gets new and changed books from the server")
    #expect(model.sync.enabled && !model.sync.running && model.fastSync?.enabled == true && model.showsDefaults)
    #expect(SourceActionsPresentation(screenServer(.GRIMMORY, stored: true, fast: {})).fastSync == nil)
    entry.lastSyncedAtEpochMillis = 1_700_000_000_000
    #expect(SourceActionsPresentation(entry).sync.line == "Synced " + formatSettingsMoment(1_700_000_000_000))
  }

  @Test("added: a reconnect closes the account page only once it has worked")
  func account() {
    let owner = SourceAccountOwner()
    var actions = screenServer(stored: true).actions
    var replies: [SignInCompletion] = []
    actions.onConnect = { replies.append($0) }
    var closed = 0
    func submit() { owner.submit(actions) { closed += 1 } }
    // Two identical validation errors need no intervening rendered state.
    for _ in 0..<2 {
      submit()
      #expect(owner.submitted)
      replies.last?(false)
      #expect(!owner.submitted && closed == 0)
    }
    actions.onPasswordChanged("x")
    #expect(closed == 0)
    submit()
    let stale = replies.last
    owner.cancel()
    submit()
    stale?(true)
    #expect(owner.submitted && closed == 0)
    replies.last?(true)
    replies.last?(true)
    #expect(!owner.submitted && closed == 1)
  }

  @Test("added: a running sync names its step, its progress never retreats, and the other sync waits")
  func jobs() {
    var entry = screenServer(stored: true, fast: {})
    entry.connection.isConnecting = true
    entry.connection.activeAction = .fastSync
    entry.connection.syncProgressLabel = "Reading history"
    entry.connection.syncProgressFraction = 0.4
    let running = SourceActionsPresentation(entry)
    #expect(running.fastSync?.running == true && running.fastSync?.title == "Syncing")
    #expect(running.fastSync?.line == "Reading history" && running.fastSync?.fraction == 0.4)
    #expect(!running.sync.running && !running.sync.enabled && running.sync.fraction == nil)
    entry.connection.syncProgressLabel = nil
    entry.connection.activeAction = .fullSync
    #expect(SourceActionsPresentation(entry).sync.line == "Asking the server what changed")
    let bar = SyncBarOwner(nil)
    #expect(bar.fill == nil)
    bar.receive(0.7)
    bar.receive(nil)
    bar.receive(0.5)
    #expect(bar.fill == 0.7)
  }

  @Test("added: the covers page says the run, the job or what preloading is for")
  func covers() {
    let run = CoverCacheFigure(.init(message: "Preloaded", result: .init(loaded: 34, total: 36, failedTitles: 2)))
    #expect(run.title == "34" && run.total == "of 36" && run.line == "Cover images loaded in the last run")
    let running = CoverCacheFigure(.init(isRunning: true, result: .init(loaded: 34, total: 36, failedTitles: 2)))
    #expect(running.title == "Loading covers" && running.total == nil && running.line == "Preloading covers")
    let idle = CoverCacheFigure(.init())
    #expect(idle.title == "Browse offline" && !idle.isProblem)
    let failed = CoverCacheFigure(.init(message: "Storage is full", isError: true))
    #expect(failed.line == "Storage is full" && failed.isProblem)
  }

  @Test("added: controlled fields, validation, Saved, Show and Hide, and AutoFill roles")
  func form() {
    typealias Field = ServerFormOwner.Field
    let owner = ServerFormOwner()
    var entry = screenServer()
    let form = ServerFormOwner.Presentation(entry.connection)
    #expect(
      form.fields.map(\.rawValue) == ["Name", "Server URL", "Backup URL", "Username", "Password"])
    #expect(!form.state.canConnect && form.button == "Connect")
    #expect(Field.backup.placeholder(form.state) == "https://books.example.com")
    #expect(ServerFormOwner.Presentation(.init(source: .KAVITA)).serverExample == "http://192.168.1.10:5000")
    #expect(ServerFormOwner.Presentation(.init(source: .GRIMMORY)).serverExample == "http://192.168.1.10:6060")
    #expect(form.fields.map(\.contentType) == [nil, .URL, .URL, .username, .password])
    #if os(iOS)
      #expect(Field.server.contentType?.native == .URL)
      #expect(Field.backup.contentType?.native == .URL)
      #expect(Field.username.contentType?.native == .username)
      #expect(Field.password.contentType?.native == .password)
    #endif
    let edits = Mutex<[String]>([])
    entry.actions.onUsernameChanged = { value in edits.withLock { $0.append(value) } }
    Field.username.binding(form.state, entry.actions).wrappedValue = "mira"
    #expect(edits.withLock { $0 } == ["mira"])
    owner.togglePassword(form.state)
    #expect(!owner.passwordVisible)
    entry.connection.password = "example"
    let eligible = entry.connection.toFormState()
    #expect(eligible.canConnect)
    owner.togglePassword(eligible)
    #expect(owner.passwordVisible)
    owner.togglePassword(eligible)
    #expect(!owner.passwordVisible)
    entry.connection.password = ""
    entry.connection.hasStoredSession = true
    let stored = ServerFormOwner.Presentation(entry.connection)
    #expect(stored.state.canConnect && stored.button == "Reconnect")
    #expect(Field.password.placeholder(stored.state) == "Saved")
    entry.connection.isConnecting = true
    entry.connection.activeAction = .connect
    let busy = ServerFormOwner.Presentation(entry.connection)
    #expect(!busy.state.canConnect && busy.connecting)
  }
}
