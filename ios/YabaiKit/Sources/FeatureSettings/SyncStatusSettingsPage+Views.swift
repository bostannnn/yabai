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
    pill = state.hasPending ? state.pillLabel() : nil
    tone = state.failedCount > 0 ? .problem : .neutral
    attempted = state.lastAttemptLabel.map { "Last tried \($0)" }
    groups = state.hasPending ? state.sourceGroups.map(Group.init) : []
    gone = state.goneRows()
  }
}

struct SyncStatusSettingsPage: View {
  @Environment(\.dynamicTypeSize) private var textSize
  private let model: SyncPagePresentation
  @Environment(\.appTheme) private var theme

  init(state: SyncSettingsUiState, retry: @escaping () -> Void, keep: @escaping () -> Void) {
    model = SyncPagePresentation(state, retry: retry, keep: keep)
  }

  var body: some View {
    if model.uploaded {
      AppSettingsGroup {
        AppSettingsRow(
          "Everything is uploaded",
          supporting:
            "Progress, reading sessions and journal entries go to your servers as you read.",
          icon: .Check)
      }
    }
    if let pill = model.pill, let retry = model.retry {
      VStack(alignment: .leading, spacing: AppLayout.sheetLabelTop) {
        let layout = textSize > .large
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.actionGap))
          : AnyLayout(HStackLayout(spacing: AppLayout.actionGap))
        layout {
          AppStatusPill(pill, tone: model.tone).fixedSize(horizontal: textSize <= .large, vertical: true)
          if let attempted = model.attempted { SettingsPageLine(attempted) }
        }
        AppButton("Retry now", action: retry)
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
