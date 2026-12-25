import CoreModel
import SwiftUI
import YabaiUI

/// What a connected server can do, as its rows say it.
struct SourceActionsPresentation {
  /// A sync that starts on a tap. While it runs the row says its step over a bar; while anything else runs it waits.
  struct Sync {
    let title: String
    let line: String
    let running: Bool
    let enabled: Bool
    let fraction: Float?

    init(_ entry: SourceSettingsEntry, title: String, idleLine: String, runs: Set<ServerConnectionAction>) {
      let state = buildServerConnectionActionState(state: entry.connection.toFormState())
      running = state.activeAction.map(runs.contains) ?? false
      self.title = running ? "Syncing" : title
      line = running ? entry.connection.syncProgressLabel ?? "Asking the server what changed" : idleLine
      enabled = running || state.canSync
      fraction = running ? entry.connection.syncProgressFraction : nil
    }
  }

  let sync: Sync
  let fastSync: Sync?
  let covers: CoverPreloadUiState
  let coversLine: CoversLine
  let showsDefaults: Bool

  init(_ entry: SourceSettingsEntry) {
    // Sync times are kept from 0.17.0 on, so an older install's library has synced before: until the next sync,
    // say what Sync does, not that it never ran.
    let synced = entry.lastSyncedAtEpochMillis.map { "Synced \(formatSettingsMoment($0))" }
    sync = Sync(
      entry, title: "Sync now", idleLine: synced ?? "Gets new and changed books from the server",
      runs: [.sync, .fullSync])
    let hasFastSync = entry.sourceType.profile.showsSettingsFastSyncAction && entry.actions.onFastSync != nil
    fastSync = hasFastSync
      ? Sync(entry, title: "Fast sync", idleLine: "Only what changed on the server lately", runs: [.fastSync]) : nil
    covers = entry.connection.coverPreload
    coversLine = FeatureSettings.coversLine(covers)
    showsDefaults = !entry.readingDirectionLibraries.isEmpty || !entry.readerModeLibraries.isEmpty
  }
}

struct CoversLine: Hashable, Sendable {
  let text: String
  let isProblem: Bool
  init(_ text: String, isProblem: Bool = false) {
    self.text = text
    self.isProblem = isProblem
  }
  static func == (lhs: Self, rhs: Self) -> Bool { textEquals(lhs.text, rhs.text) && lhs.isProblem == rhs.isProblem }
  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(text))
    hasher.combine(isProblem)
  }
}

/// The covers row's line: the job under way, what it left undone, how it went, or what it is for.
func coversLine(_ covers: CoverPreloadUiState) -> CoversLine {
  if let running = covers.runningLabel { return CoversLine(running) }
  if covers.failedTitleCount > 0 { return CoversLine(failedCoversTitle(covers.failedTitleCount), isProblem: true) }
  if let message = covers.message, covers.isError { return CoversLine(message, isProblem: true) }
  if let result = covers.result, result.total > 0 {
    return CoversLine("\(result.loaded) of \(result.total) loaded in the last run")
  }
  return CoversLine(covers.message ?? "Keep covers here for browsing offline")
}

/// "1 cover didn't download", "3 covers didn't download".
func failedCoversTitle(_ count: Int) -> String {
  count == 1 ? "1 cover didn't download" : "\(count) covers didn't download"
}

@MainActor @Observable final class SyncBarOwner {
  private(set) var fill: Float?
  init(_ reported: Float?) { receive(reported) }
  func receive(_ reported: Float?) {
    fill = syncProgressFillAfter(current: fill, reported: reported)
  }
}

/// Created only for the lifetime of one running sync. A new job starts indeterminate.
struct SyncBar: View {
  let fraction: Float?
  @State private var owner: SyncBarOwner
  init(fraction: Float?) {
    self.fraction = fraction
    _owner = State(initialValue: SyncBarOwner(fraction))
  }
  var body: some View {
    AppProgressBar(fraction: owner.fill.map(Double.init))
      .onChange(of: fraction) { _, reported in owner.receive(reported) }
  }
}

/// Sync now on a tap, and the pages for the server's covers and its reading defaults.
struct SourceActionRows: View {
  let model: SourceActionsPresentation
  let actions: RemoteSourceSettingsActions
  let onOpen: (SourceTopic) -> Void
  @Environment(\.loopColors) private var colors

  var body: some View {
    AppSettingsGroup {
      syncRow(model.sync, icon: .Refresh, glyph: nil, action: actions.onSync)
      AppSettingsRowDivider()
      if let fast = model.fastSync, let onFastSync = actions.onFastSync {
        syncRow(fast, icon: nil, glyph: "clockY", action: onFastSync)
        AppSettingsRowDivider()
      }
      AppSettingsRow(
        SourceTopic.covers.title, supporting: model.coversLine.text, glyph: "layerY",
        onClick: { onOpen(.covers) },
        buttonLabel: "\(SourceTopic.covers.title), \(model.coversLine.text)",
        supportingColor: model.coversLine.isProblem ? colors.alert : nil,
        supportingContent: {
          if model.covers.isRunning {
            AppProgressBar(fraction: model.covers.progressFraction.map(Double.init))
              .padding(.top, AppLayout.headingGap)
          }
        })
      if model.showsDefaults {
        AppSettingsRowDivider()
        AppSettingsRow(
          SourceTopic.readingDefaults.title, supporting: "Layout and direction by library", icon: .MenuBook,
          onClick: { onOpen(.readingDefaults) })
      }
    }
  }

  private func syncRow(
    _ sync: SourceActionsPresentation.Sync, icon: AppIcons?, glyph: String?, action: @escaping () -> Void
  ) -> some View {
    AppSettingsRow(
      sync.title, supporting: sync.line, icon: icon, glyph: glyph, onClick: sync.running ? nil : action,
      enabled: sync.enabled, showChevron: false, buttonLabel: "\(sync.title), \(sync.line)",
      iconTint: colors.action,
      supportingContent: {
        if sync.running { SyncBar(fraction: sync.fraction).padding(.top, AppLayout.headingGap) }
      })
  }
}
