import CoreModel
import FeatureNavigation
import FeatureTranslation
import SwiftUI
import YabaiUI

struct SettingsHubGroup {
  let label: String
  let rows: [SettingsHubRow]
}

struct SettingsHubRow {
  let title: String
  let supporting: String?
  let page: SettingsPage?
  let icon: AppIcons?
  let tone: AppStatusTone?
  let error: Bool

  init(
    _ page: SettingsPage?, _ icon: AppIcons?, _ supporting: String? = nil,
    tone: AppStatusTone? = nil, error: Bool = false
  ) {
    self.page = page
    self.title = page?.title ?? "Version"
    self.icon = icon
    self.supporting = supporting
    self.tone = tone
    self.error = error
  }
}

@MainActor @Observable final class SettingsHubState {
  private var translationSummary: String?
  private var serviceID: ObjectIdentifier?

  func observe(_ service: TranslationService?) async {
    guard !Task.isCancelled else { return }
    serviceID = service.map(ObjectIdentifier.init)
    translationSummary = nil
    guard let service else { return }
    service.start()
    do {
      for try await value in service.state {
        guard !Task.isCancelled else { return }
        translationSummary = translationHubSummary(state: value)
      }
    } catch { return }
  }

  func supporting(_ row: SettingsHubRow, service: TranslationService?) -> String? {
    guard row.page == .translation, serviceID == service.map(ObjectIdentifier.init)
    else { return row.supporting }
    return translationSummary ?? row.supporting
  }

  // Keep the order and status labels independent of form edits, closures and progress ticks.
  private struct SourceKey: Equatable {
    let source: SourceType
    let stored: Bool
    let connecting: Bool
    let action: ServerConnectionAction?
    let connectivity: SourceConnectivityState
    let lastSync: Int64?

    init(_ entry: SourceSettingsEntry) {
      source = entry.sourceType
      stored = entry.connection.hasStoredSession
      connecting = entry.connection.isConnecting
      action = entry.connection.activeAction
      connectivity = entry.connectivity
      lastSync = entry.lastSyncedAtEpochMillis
    }
  }

  private struct GroupKey: Equatable {
    let mode: ThemeMode
    let panels: [SourceType: [LibraryFilterPanel]]
    let sync: SyncSettingsUiState
    let tags: [UInt16]?
    let version: [UInt16]
    let translation: TranslationState?
  }

  @ObservationIgnored private var sourceKey: [SourceKey] = []
  @ObservationIgnored private var order: [SourceType] = []
  @ObservationIgnored private var serverRows: [SettingsHubRow] = []
  @ObservationIgnored private var groupKey: GroupKey?
  @ObservationIgnored private(set) var groups: [SettingsHubGroup] = []

  func receive(_ input: SettingsHubInput) {
    let sources = input.sources.map(SourceKey.init)
    let changed = sources != sourceKey || order != input.sourceOrder
    if changed {
      sourceKey = sources
      order = input.sourceOrder
      serverRows = Self.rows(orderedSourceSettingsEntries(input.sources, sourceOrder: order))
    }
    let key = GroupKey(
      mode: input.themeMode, panels: input.panels, sync: input.sync, tags: input.tags.map(textKey),
      version: textKey(input.version), translation: input.service?.state.value)
    guard changed || key != groupKey else { return }
    groupKey = key
    groups = Self.groups(
      themeMode: key.mode, rows: serverRows, sourceOrder: order, panels: key.panels,
      sync: key.sync, tags: input.tags, version: input.version, translation: key.translation)
  }

  static func groups(
    themeMode: ThemeMode, sources: [SourceSettingsEntry], sourceOrder: [SourceType],
    panels: [SourceType: [LibraryFilterPanel]], sync: SyncSettingsUiState, tags: String?,
    version: String, translation: TranslationState?
  ) -> [SettingsHubGroup] {
    groups(
      themeMode: themeMode, rows: rows(sources), sourceOrder: sourceOrder, panels: panels,
      sync: sync, tags: tags, version: version, translation: translation)
  }

  private static func rows(_ sources: [SourceSettingsEntry]) -> [SettingsHubRow] {
    sources.map { entry in
      let status = remoteSourceHubStatus(
        connection: entry.connection, connectivity: entry.connectivity,
        lastSyncedAtEpochMillis: entry.lastSyncedAtEpochMillis)
      return SettingsHubRow(
        .source(entry.sourceType), entry.sourceType.navigationIcon(), status.label,
        tone: status.tone)
    }
  }

  private static func groups(
    themeMode: ThemeMode, rows: [SettingsHubRow], sourceOrder: [SourceType],
    panels: [SourceType: [LibraryFilterPanel]], sync: SyncSettingsUiState, tags: String?,
    version: String, translation: TranslationState?
  ) -> [SettingsHubGroup] {
    var servers = rows
    servers.append(.init(.syncStatus, nil, sync.summaryLabel(), error: sync.failedCount > 0))
    var library = [
      SettingsHubRow(.filterChips, .FilterList, filterChipsSummary(sourceOrder, panels))
    ]
    if let tags { library.append(.init(.tags, .Sell, tags)) }
    library.append(.init(.drawerOrder, .SwapVert, drawerOrderSummary(sourceOrder)))
    var groups = [
      SettingsHubGroup(label: "Appearance", rows: [.init(.theme, .Palette, themeMode.label)]),
      SettingsHubGroup(label: "Sources", rows: servers),
      SettingsHubGroup(label: "Library", rows: library),
    ]
    if let translation {
      groups.append(
        .init(
          label: "Reading",
          rows: [
            .init(.translation, .Translate, translationHubSummary(state: translation))
          ]))
    }
    groups.append(
      .init(
        label: "About",
        rows: [
          .init(nil, .Info, version), .init(.licenses, .Description),
        ]))
    return groups
  }
}

@MainActor struct SettingsHubInput: @MainActor DynamicProperty {
  let themeMode: ThemeMode
  let sources: [SourceSettingsEntry]
  let sourceOrder: [SourceType]
  let panels: [SourceType: [LibraryFilterPanel]]
  let sync: SyncSettingsUiState
  let tags: String?
  let version: String
  let service: TranslationService?
  @State var state = SettingsHubState()

  func update() { state.receive(self) }
}

struct SettingsHub: View {
  @Environment(\.loopColors) private var colors
  private var input: SettingsHubInput
  private var state: SettingsHubState { input.state }
  private var service: TranslationService? { input.service }
  let open: (SettingsPage) -> Void
  @Environment(\.appTheme) private var theme

  init(
    themeMode: ThemeMode, sources: [SourceSettingsEntry], sourceOrder: [SourceType],
    panels: [SourceType: [LibraryFilterPanel]], sync: SyncSettingsUiState, tags: String?,
    version: String, service: TranslationService?, open: @escaping (SettingsPage) -> Void
  ) {
    self.open = open
    input = SettingsHubInput(
      themeMode: themeMode, sources: sources, sourceOrder: sourceOrder,
      panels: panels, sync: sync, tags: tags, version: version, service: service)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
      Text("Settings").appTextStyle(AppMaterialTypography.displaySmall)
        .lineLimit(1).minimumScaleFactor(0.5)
        .foregroundStyle(colors.onBackground).accessibilityAddTraits(.isHeader)
      ForEach(state.groups, id: \.label) { group in
        VStack(alignment: .leading, spacing: AppLayout.gridGap) {
          if group.label != state.groups.first?.label { AppSettingsRowDivider(inset: .zero) }
          AppSettingsGroup(label: group.label) {
            ForEach(group.rows, id: \.page) { row in
              let supporting = state.supporting(row, service: service)
              let entry = AppSettingsRow(
                row.title, supporting: supporting, icon: row.icon,
                glyph: row.page == .syncStatus ? "restartY" : nil,
                onClick: row.page.map { page in { open(page) } },
                buttonLabel: row.title + (supporting.map { ", " + $0 } ?? ""),
                supportingColor: row.error ? theme.colors.error.color : nil,
                supportingTone: row.tone, iconTint: colors.action,
                trailing: {
                  if row.page == .theme { ThemeDot() }
                })
              if row.page == nil {
                // Keep the installed version with its label as one non-interactive value.
                entry.accessibilityElement(children: .ignore)
                  .accessibilityLabel(row.title).accessibilityValue(supporting ?? "")
              } else {
                entry
              }
            }
          }
        }
      }
    }.task(latest: service.map(ObjectIdentifier.init)) { await state.observe(service) }
  }
}
