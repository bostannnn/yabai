import CoreModel
import SwiftUI
import YabaiUI

struct SourceLibraryPresentation {
  let syncRunning: Bool
  let canSync: Bool
  let syncLabel: String
  let fraction: Float?
  let fastSync: (@Sendable () -> Void)?
  let covers: CoverPreloadUiState
  let coverLabel: String
  let problem: String?
  let failureTitle: String?
  let failureSummary: String?
  var showsRemove: Bool { !covers.isRunning }
  var showsRetry: Bool { !covers.failedItems.isEmpty }

  init(_ entry: SourceSettingsEntry) {
    let form = entry.connection.toFormState()
    let action = buildServerConnectionActionState(state: form)
    canSync = action.canSync
    syncRunning = action.activeAction != nil && action.activeAction != .connect
    fraction = form.syncProgressFraction
    fastSync = entry.sourceType.profile.showsSettingsFastSyncAction ? entry.actions.onFastSync : nil
    if syncRunning {
      syncLabel = form.syncProgressLabel ?? "Syncing"
    } else if !form.hasStoredSession {
      syncLabel = "Connect to the server first"
    } else if let last = entry.lastSyncedAtEpochMillis {
      syncLabel = "Synced \(formatSettingsMoment(last))"
    } else {
      syncLabel = "Gets new and changed books from the server"
    }
    covers = entry.connection.coverPreload
    coverLabel =
      covers.runningLabel
      ?? (covers.isError ? nil : covers.message)
      ?? "For offline browsing"
    problem = covers.isError && !covers.isRunning ? covers.message : nil
    let failures = covers.failedItems
    failureTitle =
      failures.isEmpty
      ? (problem == nil ? nil : "Covers didn't download") : failedCoversTitle(covers.failedTitleCount)
    failureSummary = failures.isEmpty ? problem : failedCoversLine(failures.map(\.title), total: covers.failedTitleCount)
  }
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

@MainActor @Observable final class LibraryGroupOwner {
  var syncMenu = false
  var coverMenu = false
  private(set) var expanded = false
  func toggleReasons() { expanded.toggle() }
  func clearReasons() { expanded = false }
}

struct SourceLibraryGroup: View {
  let model: SourceLibraryPresentation
  let actions: RemoteSourceSettingsActions
  @State private var owner = LibraryGroupOwner()
  @State private var showCache = false
  @Environment(\.loopColors) private var colors
  @Environment(\.appTheme) private var theme
  @Environment(\.dynamicTypeSize) private var textSize
  private static let barWidth: CGFloat = 320

  var body: some View {
    AppSettingsGroup() {
      syncRow
      AppSettingsRowDivider(inset: AppSettingsDefaults.dividerInsetNoIcon)
      coversRow
      failureRow
    }
      .modifier(AppSideSheet(isPresented: $showCache, title: "Cached covers", height: .content, loop: true) {
        CoverCacheDetails(model: model)
      } primaryAction: {
        CoverCacheActions(covers: model.covers, actions: actions)
      })
      .onChange(of: model.failureTitle == nil) { _, gone in if gone { owner.clearReasons() } }
      .onChange(of: model.showsRemove) { _, shown in if !shown { owner.coverMenu = false } }
  }

  private var syncRow: some View {
    @Bindable var owner = owner
    return AppSettingsRow(
      "Refresh library", supporting: model.syncLabel, icon: .Refresh, iconTint: colors.action,
      supportingContent: {
        if model.syncRunning {
          SyncBar(fraction: model.fraction).frame(maxWidth: Self.barWidth).padding(
            .top, AppLayout.countGap)
        }
      },
      trailing: {
        HStack(spacing: AppLayout.smallGap) {
          AppButton(enabled: model.canSync, action: actions.onSync) {
            if model.syncRunning { AppButtonSpinner() } else { Text("Sync now") }
          }.accessibilityLabel(model.syncRunning ? "Syncing" : "Sync now")
          if let fastSync = model.fastSync {
            RowMoreMenu(label: "More ways to sync", expanded: $owner.syncMenu) {
              AppMenuItem("Fast sync", enabled: model.canSync) {
                owner.syncMenu = false
                fastSync()
              }
            }
          }
        }.fixedSize(horizontal: !textSize.isAccessibilitySize, vertical: true)
      })
  }

  private var coversRow: some View {
    @Bindable var owner = owner
    return AppSettingsRow(
      "Cached covers", supporting: model.coverLabel, glyph: "layerY",
      onClick: { showCache = true }, showChevron: false, iconTint: colors.action,
      supportingContent: {
        if model.covers.isRunning {
          AppProgressBar(fraction: model.covers.progressFraction.map(Double.init))
            .frame(maxWidth: Self.barWidth).padding(.top, AppLayout.countGap)
        }
      },
      trailing: {
        HStack(spacing: AppLayout.smallGap) {
          if model.showsRemove {
            AppTonalButton(enabled: model.covers.canStart, action: actions.onPreloadCovers) {
              if model.covers.isClearingCache { AppButtonSpinner() } else { Text("Preload") }
            }.accessibilityLabel(model.covers.isClearingCache ? "Removing cached covers" : "Preload covers")
            RowMoreMenu(label: "More for cached covers", expanded: $owner.coverMenu) {
              AppMenuItem(
                "Remove cached covers", enabled: model.covers.canClearCache, destructive: true
              ) {
                owner.coverMenu = false
                actions.onClearCoverCache()
              }
            }
          } else {
            AppTextButton("Cancel", action: actions.onCancelCoverPreload)
              .accessibilityLabel("Cancel cover preload")
          }
        }.fixedSize(horizontal: !textSize.isAccessibilitySize, vertical: true)
      })
  }

  @ViewBuilder private var failureRow: some View {
    if let title = model.failureTitle {
      AppSettingsRowDivider()
      AppSettingsRow(
        title, supporting: model.failureSummary, icon: .ErrorOutline,
        onClick: model.showsRetry ? { owner.toggleReasons() } : nil, showChevron: false,
        iconTint: theme.colors.error.color,
        supportingContent: {
          if owner.expanded && model.showsRetry {
            VStack(alignment: .leading, spacing: AppLayout.smallGap) {
              ForEach(Array(model.covers.failedItems.enumerated()), id: \.offset) { _, failure in
                SettingsPageLine(
                  "\(failure.title): \(failure.reason)",
                  style: DesignTokens.Typography.bodySmall)
              }
            }.padding(.top, AppLayout.headingGap)
          }
        },
        trailing: {
          if model.showsRetry {
            AppTextButton(
              "Retry", enabled: model.covers.canRetryFailed, action: actions.onRetryFailedCovers)
              .accessibilityLabel("Retry failed covers")
          }
        })
    }
  }
}

private struct RowMoreMenu<Content: View>: View {
  let label: String
  @Binding var expanded: Bool
  @ViewBuilder let content: () -> Content
  var body: some View {
    AppMenu(
      expanded: $expanded,
      label: {
        AppIconButton(.MoreVert, label: label) { expanded = true }
      }, content: content)
  }
}
