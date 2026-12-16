import SwiftUI
import YabaiUI

struct SyncPagePresentation {
  struct Group {
    let label: String
    let rows: [SyncQueueRow]
    let hidden: Int
    let lastError: String?
    init(_ group: SyncSettingsSourceGroup) {
      let all = group.queueRows()
      label = group.sourceLabel
      rows = Array(all.prefix(MaxVisibleSyncRowsPerSource))
      hidden = all.count - rows.count
      lastError = group.lastError.map { "Last error: \($0)" }
    }
  }
  let retry: (() -> Void)?
  let keep: (() -> Void)?
  let pendingCount: Int
  let since: String?
  let pill: String?
  let tone: AppStatusTone
  let attempted: String?
  let groups: [Group]
  let gone: [SyncQueueRow]
  var uploaded: Bool { pill == nil && gone.isEmpty }

  init(
    _ state: SyncSettingsUiState, retry: @escaping () -> Void = {}, keep: @escaping () -> Void = {}
  ) {
    self.retry = state.hasPending ? retry : nil
    self.keep = state.goneItems.isEmpty ? nil : keep
    pendingCount = state.pendingCount
    since = state.waitingSinceLabel.map { "Since \($0)" }
    pill = state.hasPending ? state.pillLabel() : nil
    tone = state.failedCount > 0 ? .problem : .neutral
    attempted = state.lastAttemptLabel.map { "Last tried \($0)" }
    groups = state.hasPending ? state.sourceGroups.map(Group.init) : []
    gone = state.goneRows()
  }
}

struct SyncStatusSettingsPage: View {
  @Environment(\.loopColors) private var colors
  private let model: SyncPagePresentation
  @Environment(\.appTheme) private var theme

  init(state: SyncSettingsUiState, retry: @escaping () -> Void, keep: @escaping () -> Void) {
    model = SyncPagePresentation(state, retry: retry, keep: keep)
  }

  var body: some View {
    if model.pill == nil {
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        HStack(spacing: AppLayout.actionGap) {
          Text("Up to date").loopText(LoopType.title).foregroundStyle(colors.onBackground)
            .accessibilityAddTraits(.isHeader)
          Spacer()
          AppIcon(.Check, size: AppLayout.smallIcon).foregroundStyle(colors.positive)
            .accessibilityHidden(true)
        }
        Text(model.uploaded ? "Everything is uploaded" : "No pending uploads for books in your library")
          .loopText(LoopType.body).foregroundStyle(colors.muted)
      }
    }
    if let pill = model.pill, let retry = model.retry {
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: AppLayout.headingGap) {
            pendingTitle(pill).fixedSize()
            Spacer(minLength: .zero)
            retryButton(retry).fixedSize()
          }
          VStack(alignment: .leading, spacing: .zero) {
            pendingTitle(pill)
            retryButton(retry)
          }
        }
        let timing = [model.since, model.attempted].compactMap { $0 }.joined(separator: " · ")
        if !timing.isEmpty {
          Text(timing).loopText(LoopType.sourceDescription).foregroundStyle(colors.muted)
        }
      }
      ForEach(Array(model.groups.enumerated()), id: \.offset) { _, group in
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
          AppSettingsGroup(label: group.label) {
            rows(group.rows, queued: true)
            if group.hidden > 0 {
              SettingsPageLine("and \(group.hidden) more", style: DesignTokens.Typography.bodySmall)
                .padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.sheetLabelTop)
            }
          }
          if let error = group.lastError {
            SettingsPageLine(error, error: true, style: DesignTokens.Typography.bodySmall)
              .padding(.horizontal, AppLayout.inset)
          }
        }
      }
    }
    if let keep = model.keep {
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        AppSettingsGroup(label: "No longer in your library") { rows(model.gone, queued: false) }
        SettingsPageLine(
          "These books left your library on the server, so what you read in them can't upload. Keep it on this device: your journal keeps it and the app stops trying.",
          style: DesignTokens.Typography.bodySmall
        ).padding(.horizontal, AppLayout.inset)
        AppTonalButton("Keep on this device", action: keep).padding(.horizontal, AppLayout.inset)
      }
    }
  }

  private func pendingTitle(_ status: String) -> some View {
    Text("\(model.pendingCount) pending").loopText(LoopType.connectionTitle)
      .foregroundStyle(colors.onBackground)
      .accessibilityLabel(status).accessibilityAddTraits(.isHeader)
  }

  private func retryButton(_ retry: @escaping () -> Void) -> some View {
    AppTextButton(contentColor: colors.positive, action: retry) {
      HStack(spacing: AppLayout.smallGap) {
        AppIcon(.Refresh, size: AppLayout.smallIcon).accessibilityHidden(true)
        Text("Retry now").loopText(LoopType.action)
      }
    }
  }

  private func rows(_ values: [SyncQueueRow], queued: Bool) -> some View {
    ForEach(Array(values.enumerated()), id: \.offset) { index, row in
      if index > 0 { AppSettingsRowDivider(inset: AppSettingsDefaults.dividerInsetNoIcon) }
      AppSettingsRow(
        row.title, supporting: row.line,
        trailing: {
          if queued {
            Text(row.failed ? "Failed" : "Waiting").appTextStyle(AppMaterialTypography.labelLarge)
              .foregroundStyle(theme.colors[row.failed ? .error : .onSurfaceVariant].color)
          }
        })
    }
  }
}
