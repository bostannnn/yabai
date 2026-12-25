import CoreModel
import FeatureReaderPreferences
import Foundation
import Testing
import YabaiUI

@testable import FeatureSettings

struct AddedSettingsParityTests {
  @Test func removedSourceSettingsPageIsUnknown() {
    #expect(SettingsPage.fromKey("source:STUMP") == nil)
  }

  @Test("added: every theme storage value round-trips and unknown or nil values give System")
  func themeStorage() {
    let values = [
      "system", "paper", "graphite", "high_contrast", "oled_reader", "sepia_reading", "terminal_95",
      "crimson_court", "panel_pop", "blueprint", "vhs_night", "detective_file", "light", "dark",
    ]
    #expect(ThemeMode.allCases.map(\.storageValue) == values)
    for theme in ThemeMode.allCases {
      #expect(ThemeMode.fromStorageValue(theme.storageValue) == theme)
    }
    for unknown in [nil, "", "unknown", "DARK", " paper "] as [String?] {
      #expect(ThemeMode.fromStorageValue(unknown) == .system)
    }
  }

  @Test("added: settingsEntries is the twelve visible themes in Kotlin order")
  func visibleThemes() {
    #expect(
      ThemeMode.settingsEntries == [
        .system, .paper, .graphite, .highContrast, .oledReader, .sepiaReading, .terminal95,
        .crimsonCourt, .panelPop, .blueprint, .vhsNight, .detectiveFile,
      ])
    #expect(!ThemeMode.light.isAvailableInSettings)
    #expect(!ThemeMode.dark.isAvailableInSettings)
    #expect(ThemeMode.allCases.filter(\.followsDevice) == [.system])
    #expect(ThemeMode.allCases.allSatisfy { !$0.usesDynamicColor })
    #expect(ThemeMode.system.label == "Follow device")
    #expect(
      ThemeMode.system.description
        == "Use Paper in light mode and Graphite in dark mode.")
    #expect(ThemeMode.light.previewSwatches == ThemeMode.paper.previewSwatches)
    #expect(ThemeMode.dark.previewSwatches == ThemeMode.graphite.previewSwatches)
  }

  @Test("added: empty license names restore but lowercase source names do not")
  func pageKeys() {
    #expect(SettingsPage.fromKey("license:") == .license(""))
    #expect(SettingsPage.fromKey("source:kavita") == nil)
    #expect(SettingsPage.fromKey("source:") == nil)
    #expect(SettingsPage.fromKey(SettingsPage.tags.key) == .tags)
    #expect(SettingsPage.fromKey(SettingsPage.translation.key) == .translation)
    let pages: [SettingsPage] =
      [
        .theme, .filterChips, .tags, .drawerOrder, .syncStatus, .translation, .licenses,
        .license("Manrope"),
      ] + SourceType.allCases.map(SettingsPage.source)
    #expect(
      pages.map(\.title) == [
        "Theme", "Filter chips", "Tags", "Source order", "Reading progress sync", "Translation",
        "Open-source licenses", "Manrope",
      ] + SourceType.allCases.map { $0.displayName() })
  }

  @Test("added: 31 December read on 1 January is a dated prior year in both formatters")
  func yearBoundary() {
    let then = settingsTestMoment(2025, 12, 31, 23, 45, zone: .gmt)
    let now = settingsTestMoment(2026, 1, 1, 0, 15, zone: .gmt)
    #expect(formatSettingsMoment(then, now, zone: .gmt) == "31 Dec 2025")
    #expect(formatSettingsShortMoment(then, now, zone: .gmt) == "31 Dec 2025")
  }

  @Test("added: date and source status formatters use the injected non-UTC zone")
  func fixedZone() {
    let zone = TimeZone(secondsFromGMT: 5 * 3600 + 30 * 60)!
    let now = settingsTestMoment(2026, 10, 23, 1, 0, zone: zone)
    let then = settingsTestMoment(2026, 10, 23, 0, 15, zone: zone)
    #expect(formatSettingsMoment(then, now, zone: zone) == "today at 00:15")
    #expect(formatSettingsShortMoment(then, now, zone: zone) == "00:15")
    let previous = settingsTestMoment(2026, 10, 22, 23, 50, zone: zone)
    #expect(formatSettingsMoment(previous, now, zone: zone) == "yesterday at 23:50")
    #expect(formatSettingsShortMoment(previous, now, zone: zone) == "yesterday")
    let earlier = settingsTestMoment(2026, 10, 20, 1, 0, zone: zone)
    #expect(formatSettingsShortMoment(earlier, now, zone: zone) == "20 Oct")
    let connection = RemoteSourceConnectionUiState(source: .KAVITA, hasStoredSession: true)
    #expect(
      remoteSourceHubStatus(
        connection: connection, connectivity: .Online, lastSyncedAtEpochMillis: then,
        nowEpochMillis: now, zone: zone
      ).label == "Synced 00:15")
    #expect(
      firstSyncState(connection, lastSyncedAtEpochMillis: then, nowEpochMillis: now, zone: zone)
        .detail == "Synced today at 00:15")
  }

  @Test("added: host labels trim surrounding spaces without requiring a scheme")
  func noSchemeHost() {
    #expect(settingsHostLabel("  books.example.org:8080/// \t") == "books.example.org:8080")
    #expect(settingsHostLabel("\t  ") == "")
    #expect(settingsHostLabel("server/path/") == "server/path")
  }

  @Test("added: failed covers with zero and two distinct titles")
  func failedCovers() {
    #expect(failedCoversLine([]) == "")
    #expect(
      failedCoversLine(["Star Courier #2", "Iron Garden #3"]) == "Star Courier #2, Iron Garden #3")
  }

  @Test("added: queueRows groups in arrival order and retains rows beyond the visible limit")
  func queueRows() {
    var items = (0..<(MaxVisibleSyncRowsPerSource + 2)).map {
      SyncSettingsItemRow(
        title: "Book \($0)", artifactLabel: "Reading session", stateLabel: "Queued",
        updatedAtLabel: "since 20 Oct")
    }
    items.append(
      SyncSettingsItemRow(
        title: "Book 0", subtitle: "ignored", artifactLabel: "Reading session",
        stateLabel: "Queued", updatedAtLabel: "since 21 Oct"))
    items.append(
      SyncSettingsItemRow(title: "Book 0", artifactLabel: "Reading session", stateLabel: "Failed"))
    items.append(
      SyncSettingsItemRow(title: "Book 1", artifactLabel: "Progress", stateLabel: "Queued"))
    items.append(
      SyncSettingsItemRow(title: "Book 1", artifactLabel: "Progress", stateLabel: "Queued"))
    let rows = SyncSettingsSourceGroup(
      sourceLabel: "Kavita", stateLabel: "Online", queuedCount: 0, failedCount: 0, items: items
    ).queueRows()
    let expected =
      [SyncQueueRow(title: "Book 0", line: "2 reading sessions · since 21 Oct", failed: false)]
      + (1..<(MaxVisibleSyncRowsPerSource + 2)).map {
        SyncQueueRow(title: "Book \($0)", line: "Reading session · since 20 Oct", failed: false)
      }
      + [
        SyncQueueRow(title: "Book 0", line: "Reading session", failed: true),
        SyncQueueRow(title: "Book 1", line: "2 progress updates", failed: false),
      ]
    #expect(rows == expected)
    #expect(rows.count > MaxVisibleSyncRowsPerSource)
  }

  @Test("added: goneRows keeps book and artifact order beyond the visible limit")
  func goneRows() {
    var items = (0..<(MaxVisibleSyncRowsPerSource + 2)).map {
      SyncSettingsGoneItem(
        bookKey: "key-\($0)", title: "Book \($0)", sourceLabel: "Grimmory",
        artifactLabel: "Journal entry")
    }
    items.append(
      SyncSettingsGoneItem(
        bookKey: "key-0", title: "Renamed title", sourceLabel: "Ignored",
        artifactLabel: "Journal entry"))
    items.append(
      SyncSettingsGoneItem(
        bookKey: "key-0", title: "Renamed title", sourceLabel: "Ignored", artifactLabel: "Progress")
    )
    let state = SyncSettingsUiState(goneItems: items)
    let expected =
      [SyncQueueRow(title: "Book 0", line: "Grimmory · 2 journal entries, Progress", failed: false)]
      + (1..<(MaxVisibleSyncRowsPerSource + 2)).map {
        SyncQueueRow(title: "Book \($0)", line: "Grimmory · Journal entry", failed: false)
      }
    #expect(state.goneRows() == expected)
    #expect(state.goneBookCount == MaxVisibleSyncRowsPerSource + 2)
  }

  @Test("added: queue label branches preserve Kotlin counts and optional wording")
  func syncLabels() {
    #expect(!SyncSettingsUiState().hasPending)
    #expect(SyncSettingsUiState(pendingCount: 1).hasPending)
    #expect(
      SyncSettingsUiState(pendingCount: 2, waitingSinceLabel: "20 Oct").pillLabel()
        == "2 waiting since 20 Oct")
    #expect(SyncSettingsUiState(pendingCount: 2).pillLabel() == "2 waiting")
    #expect(
      SyncSettingsUiState(queuedCount: 1, failedCount: 1).pillLabel() == "1 failed, 1 waiting")
    #expect(SyncSettingsUiState(failedCount: 2).pillLabel() == "2 failed")
    #expect(SyncSettingsUiState(failedCount: 2).detailLabel() == "2 failed")
    #expect(SyncSettingsUiState(queuedCount: 2).detailLabel() == "2 queued")
    #expect(SyncSettingsUiState().detailLabel() == "Nothing waiting")
    #expect(SyncSettingsUiState().goneRows().isEmpty)
    #expect(
      SyncSettingsSourceGroup(sourceLabel: "", stateLabel: "", queuedCount: 0, failedCount: 0)
        .queueRows().isEmpty)
  }

  @Test("added: reader modes filter and stably sort mixed library types with paged defaults")
  func modeRows() {
    let libraries = [
      Library(id: "z", sourceType: .KAVITA, title: "zebra", contentType: .BOOKS),
      Library(id: "a", sourceType: .KAVITA, title: "Alpha", contentType: .COMICS),
      Library(id: "a2", sourceType: .KAVITA, title: "alpha", contentType: .BOOKS),
      Library(id: "other", sourceType: .GRIMMORY, title: "A", contentType: .COMICS),
    ]
    let rows = buildComicReaderModeLibraryRows(
      availableLibraries: libraries,
      preferences: ComicReaderModePreferences(libraryModesById: ["a2": .verticalScroll]),
      sourceType: .KAVITA)
    #expect(
      rows == [
        ReaderModeLibraryUiState(libraryId: "a", title: "Alpha", mode: .paged),
        ReaderModeLibraryUiState(libraryId: "a2", title: "alpha", mode: .verticalScroll),
        ReaderModeLibraryUiState(libraryId: "z", title: "zebra", mode: .paged),
      ])
    #expect(
      buildComicReaderModeLibraryRows(
        availableLibraries: [],
        preferences: ComicReaderModePreferences(libraryModesById: ["stale": .verticalScroll]),
        sourceType: .KAVITA
      ).isEmpty)
    let directionRows = buildComicReadingDirectionLibraryRows(
      availableLibraries: libraries, preferences: ComicReadingDirectionPreferences(),
      sourceType: .KAVITA)
    #expect(directionRows.map(\.libraryId) == ["a", "a2", "z"])
  }

  @Test("added: connection validation and form projection preserve every field")
  func connectionValidation() {
    var connection = RemoteSourceConnectionUiState(
      source: .KAVITA, baseUrl: "https://books.example.com", username: "reader", password: "secret")
    #expect(connection.canSubmit)
    for key in [\RemoteSourceConnectionUiState.displayName, \.baseUrl, \.username] {
      var blank = connection
      blank[keyPath: key] = " \t\n"
      #expect(!blank.canSubmit)
    }
    connection.password = ""
    #expect(!connection.canSubmit)
    connection.hasStoredSession = true
    #expect(connection.canSubmit)
    connection.isConnecting = true
    #expect(!connection.canSubmit)
    connection.activeAction = .fullSync
    connection.syncProgressFraction = 0.3
    connection.syncProgressLabel = "Syncing"
    connection.message = "failure"
    connection.isError = true
    #expect(
      connection.toFormState()
        == ServerConnectionFormState(
          displayName: connection.displayName, baseUrl: connection.baseUrl,
          backupBaseUrl: connection.backupBaseUrl, username: "reader", password: "",
          hasStoredSession: true, isConnecting: true, activeAction: .fullSync,
          syncProgressFraction: 0.3, syncProgressLabel: "Syncing", message: "failure",
          isError: true, canConnect: false))
    let local = RemoteSourceConnectionUiState(source: .LOCAL)
    #expect(local.displayName == "" && local.baseUrl == "" && local.backupBaseUrl == "")
  }

  @Test("added: cover actions are gated by running and clearing state")
  func coverActions() {
    let failure = CoverPreloadFailureUiItem(title: "Book", variant: "cover", reason: "timeout")
    for running in [false, true] {
      for clearing in [false, true] {
        let state = CoverPreloadUiState(
          isRunning: running, isClearingCache: clearing, failedItems: [failure])
        #expect(state.canStart == (!running && !clearing))
        #expect(state.canClearCache == (!running && !clearing))
        #expect(state.canRetryFailed == (!running && !clearing))
      }
    }
    #expect(!CoverPreloadUiState().canRetryFailed)
  }

  @Test("added: connected status and source choice lines cover every source and state")
  func statusAndChoices() {
    #expect(serverConnectionStatus(.Offline) == SourceHubStatus(label: "Offline", tone: .neutral))
    #expect(serverConnectionStatus(.Checking) == SourceHubStatus(label: "Checking", tone: .neutral))
    for state in [SourceConnectivityState.Online, .Unknown] {
      #expect(serverConnectionStatus(state) == SourceHubStatus(label: "Connected", tone: .good))
    }
    #expect(SourceType.KAVITA.startChoiceLine() == "Manga, comics and books from a Kavita server")
    #expect(SourceType.GRIMMORY.startChoiceLine() == "Books from a Grimmory server")
    #expect(SourceType.LOCAL.startChoiceLine() == "Import EPUB, PDF, CBZ or CBR files")
    #expect(
      serverAccountLine(
        RemoteSourceConnectionUiState(source: .KAVITA, backupBaseUrl: "  ", username: " reader "))
        == " reader ")
  }

  @Test("added: first-sync precedence preserves nil actions and blank errors")
  func firstSyncPrecedence() {
    var connection = RemoteSourceConnectionUiState(
      source: .KAVITA, isConnecting: true, message: "error", isError: true)
    #expect(firstSyncState(connection, lastSyncedAtEpochMillis: nil).running)
    #expect(
      remoteSourceHubStatus(
        connection: connection, connectivity: .Offline, lastSyncedAtEpochMillis: nil
      ).label == "Connecting")
    connection.isConnecting = false
    #expect(firstSyncState(connection, lastSyncedAtEpochMillis: nil, startingSync: true).failed)
    connection.message = " \t"
    #expect(firstSyncState(connection, lastSyncedAtEpochMillis: nil).notStarted)
    for action in [ServerConnectionAction.sync, .fastSync, .fullSync] {
      connection.isConnecting = true
      connection.activeAction = action
      #expect(
        remoteSourceHubStatus(
          connection: connection, connectivity: .Offline, lastSyncedAtEpochMillis: nil
        ).label == "Syncing")
    }
  }

  @Test(
    "added: notice parsing supports CRLF, missing rules, empty input and uppercase full-text marker"
  )
  func noticeEdges() {
    #expect(parseNoticeBlocks("").isEmpty)
    #expect(parseThirdPartyNotices("") == ThirdPartyNotices(components: [], fullText: []))
    let parsed = parseThirdPartyNotices(
      "Preamble\r\n\r\n## Library (a helper)\rText: FULL TEXT FOLLOWS.\r\n")
    #expect(
      parsed.components == [
        NoticeComponent(
          name: "Library", about: "A helper", paragraphs: ["Text: FULL TEXT FOLLOWS."],
          includesFullText: true)
      ])
    #expect(parsed.fullText.isEmpty)
    #expect(parseThirdPartyNotices("## Library\nBody").components.first?.about == nil)
  }

  @Test("added: stable UTF-16 keys keep distinct spellings in grouping and equality")
  func literalKeys() {
    let a = "Caf\u{00e9}"
    let b = "Cafe\u{0301}"
    #expect(failedCoversLine([a, b]) == a + ", " + b)
    let items = [
      SyncSettingsGoneItem(bookKey: a, title: a, sourceLabel: "Kavita", artifactLabel: "Progress"),
      SyncSettingsGoneItem(bookKey: b, title: b, sourceLabel: "Kavita", artifactLabel: "Progress"),
    ]
    #expect(SyncSettingsUiState(goneItems: items).goneBookCount == 2)
    #expect(SyncSettingsUiState(goneItems: items).goneRows().count == 2)
    #expect(SettingsPage.license(a) != .license(b))
    #expect(Set([SettingsPage.license(a), .license(b)]).count == 2)
  }

  @Test("added: form breakpoint is inclusive and theme groups omit empty groups")
  func boundaries() {
    #expect(!resolveSettingsAdaptiveLayout(widthDp: 559).useTwoColumnServerForm)
    #expect(resolveSettingsAdaptiveLayout(widthDp: 560).useTwoColumnServerForm)
    #expect(themeTileGroups([]).isEmpty)
    #expect(themeTileGroups([.dark]).map(\.0) == ["Dark"])
    let defaults = SourceType.allCases.map {
      "\(resolveLibraryFilterPanels(sourceType: $0, preferredPanels: nil).count) in \($0.displayName())"
    }.joined(separator: ", ")
    #expect(filterChipsSummary([], [:]) == defaults)
  }
}
