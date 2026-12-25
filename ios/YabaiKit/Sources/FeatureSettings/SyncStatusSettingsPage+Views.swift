import CoreModel
import SwiftUI
import YabaiUI

struct SyncPagePresentation {
  struct Group {
    let label: String
    let rows: [SyncQueueRow]
    let hidden: Int
    let problem: ServerProblem?
    init(_ group: SyncSettingsSourceGroup) {
      let all = group.queueRows()
      label = group.sourceLabel
      rows = Array(all.prefix(MaxVisibleSyncRowsPerSource))
      hidden = all.count - rows.count
      problem = group.lastError.map { uploadProblem(group.sourceType, $0) }
    }
  }
  let retry: (() -> Void)?
  let keep: (() -> Void)?
  let pendingCount: Int
  let pill: String?
  /// "Since 20 Oct · Last tried today at 09:14"
  let timing: String?
  let groups: [Group]
  let gone: [SyncQueueRow]
  /// The waiting books the catalog still has, for their covers.
  let books: ModelStringMap<ReadableItem>
  var uploaded: Bool { pill == nil && gone.isEmpty }

  init(
    _ state: SyncSettingsUiState, catalog: [ReadableItem] = [],
    retry: @escaping () -> Void = {}, keep: @escaping () -> Void = {}
  ) {
    self.retry = state.hasPending ? retry : nil
    self.keep = state.goneItems.isEmpty ? nil : keep
    pendingCount = state.pendingCount
    pill = state.hasPending ? state.pillLabel() : nil
    let times = [
      state.waitingSinceLabel.map { "Since \($0)" }, state.lastAttemptLabel.map { "Last tried \($0)" },
    ].compactMap { $0 }
    timing = times.isEmpty ? nil : times.joined(separator: " · ")
    groups = state.hasPending ? state.sourceGroups.map(Group.init) : []
    gone = state.goneRows()
    let waiting = ModelStringSet(groups.flatMap { $0.rows.compactMap(\.itemId) })
    books = groups.isEmpty ? [:] : ModelStringMap(catalog.filter { waiting.contains($0.id) }.map { ($0.id, $0) })
  }
}

/// What waits to upload to the servers, and why. With nothing waiting it says so. With a queue: how many and since
/// when, when it last tried, Retry now, then each source with its books (a book's reading sessions on one row, beside
/// its cover) and the server's last answer in plain words. Last, the books no longer in the library, whose uploads
/// can't go anywhere, with Keep on this device.
struct SyncStatusSettingsPage: View {
  private let model: SyncPagePresentation
  private let cover: (@MainActor (ReadableItem) -> AnyView)?
  @Environment(\.loopColors) private var colors
  @Environment(\.dynamicTypeSize) private var textSize

  init(
    state: SyncSettingsUiState, catalog: [ReadableItem] = [],
    cover: (@MainActor (ReadableItem) -> AnyView)? = nil, retry: @escaping () -> Void, keep: @escaping () -> Void
  ) {
    model = SyncPagePresentation(state, catalog: catalog, retry: retry, keep: keep)
    self.cover = cover
  }

  var body: some View {
    if model.pill == nil { current }
    if let pill = model.pill, let retry = model.retry {
      queue(pill, retry)
      ForEach(Array(model.groups.enumerated()), id: \.offset) { _, group in
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
          AppSettingsGroup(label: group.label) {
            rows(group.rows, queued: true)
            if group.hidden > 0 {
              SettingsPageLine("and \(group.hidden) more", style: DesignTokens.Typography.bodySmall)
                .padding(.bottom, AppLayout.sheetLabelTop)
            }
          }
          if let problem = group.problem { ServerProblemText(problem: problem) }
        }
      }
    }
    if let keep = model.keep {
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        AppSettingsGroup(label: "No longer in your library") { rows(model.gone, queued: false) }
        SettingsPageLine(
          "These books left your library on the server, so what you read in them can't upload. Keep it on this device: your journal keeps it and the app stops trying.",
          style: DesignTokens.Typography.bodySmall
        )
        AppTonalButton("Keep on this device", action: keep)
      }
    }
  }

  private var current: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      HStack(spacing: AppLayout.actionGap) {
        Text("Up to date").loopText(LoopSettingsLayout.state).foregroundStyle(colors.onBackground)
          .accessibilityAddTraits(.isHeader)
        Spacer(minLength: .zero)
        AppIcon(.Check).foregroundStyle(colors.positive).accessibilityHidden(true)
      }
      Text(model.uploaded ? "Everything is uploaded" : "No pending uploads for books in your library")
        .loopText(DesignTokens.Typography.bodyMedium).foregroundStyle(colors.muted)
    }
  }

  private func queue(_ pill: String, _ retry: @escaping () -> Void) -> some View {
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
      if let timing = model.timing {
        Text(timing).loopText(DesignTokens.Typography.bodyMedium).foregroundStyle(colors.muted)
      }
    }
  }

  private func pendingTitle(_ status: String) -> some View {
    Text("\(model.pendingCount) pending").loopText(LoopSettingsLayout.state)
      .foregroundStyle(colors.onBackground)
      .accessibilityLabel(status).accessibilityAddTraits(.isHeader)
  }

  private func retryButton(_ retry: @escaping () -> Void) -> some View {
    AppButton(kind: .text, horizontalPadding: .zero, contentColor: colors.action, action: retry) {
      HStack(spacing: AppLayout.headingGap) {
        AppIcon(.Refresh, size: AppLayout.fieldIcon).accessibilityHidden(true)
        Text("Retry now")
      }
    }.minimumTouchTarget().accessibilityLabel("Retry now")
  }

  private func rows(_ values: [SyncQueueRow], queued: Bool) -> some View {
    ForEach(Array(values.enumerated()), id: \.offset) { index, row in
      if index > 0 { AppSettingsRowDivider(inset: AppSettingsDefaults.dividerInsetNoIcon) }
      let large = textSize.isAccessibilitySize
      AppBookRow(
        row.title, titleLineLimit: large ? nil : 2,
        cover: { jacket(row.itemId.flatMap { model.books[$0] }) },
        supporting: {
          AppBookRowLine(row.line, maxLines: large ? 4 : 2)
          if queued && large { state(row) }
        },
        trailing: { if queued && !large { state(row) } }
      ).accessibilityElement(children: .combine)
    }
  }

  private func state(_ row: SyncQueueRow) -> some View {
    Text(row.failed ? "Failed" : "Waiting").loopText(AppMaterialTypography.labelLarge)
      .foregroundStyle(row.failed ? colors.danger : colors.muted)
  }

  /// The book's cover; a book the catalog no longer has keeps the space with a book's glyph.
  @ViewBuilder private func jacket(_ book: ReadableItem?) -> some View {
    if let book, let cover {
      SettingsJacket(item: book, cover: cover).accessibilityHidden(true)
    } else {
      RoundedRectangle(cornerRadius: AppLayout.coverEdgeCorner).fill(colors.soft)
        .overlay { AppIcon(.MenuBook).foregroundStyle(colors.muted) }
        .accessibilityHidden(true)
    }
  }
}
