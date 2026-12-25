import CoreModel
import Observation
import SwiftUI
import YabaiUI

struct JournalItemPage: View {
  @Environment(\.appTheme) private var theme
  @Environment(\.loopColors) private var colors
  @Environment(\.colorSchemeContrast) private var contrast

  // The field sits below the raised tint in LoopPanelFill. Flat panels use their own fill.
  private var reviewBackground: Color {
    if theme.id == .oled { return colors.surfaceContainer }
    return colors.highContrast || contrast == .increased ? colors.raised : colors.background
  }

  let summary: JournalItemSummary
  let onSave: (JournalItemRef, Int?, String) -> Void
  let onOpen: ((ReadableItem) -> Void)?
  let onRemove: () -> Void
  @State private var owner: JournalItemPageState
  init(summary: JournalItemSummary, onSave: @escaping (JournalItemRef, Int?, String) -> Void, onOpen: ((ReadableItem) -> Void)?, onRemove: @escaping () -> Void) {
    self.summary = summary; self.onSave = onSave; self.onOpen = onOpen; self.onRemove = onRemove
    _owner = State(initialValue: JournalItemPageState(summary: summary, onSave: onSave))
  }
  var body: some View {
    @Bindable var review = owner.review.state
    VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
      JournalPageTitle("Reading journal", summary: nil)
      HStack(alignment: .top, spacing: AppLayout.smallIcon) {
        JournalCoverArt(item: summary.item, catalogItem: summary.catalogItem, imageVariant: .Grid)
          .frame(width: JournalSheetDefaults.cover, height: JournalSheetDefaults.cover * 1.5)
        VStack(alignment: .leading, spacing: AppLayout.smallGap) {
          Text(summary.item.displayTitle).loopText(LoopType.journalTitle).lineLimit(3)
          if let subtitle = summary.item.displaySubtitle { Text(subtitle).appTextStyle(DesignTokens.Typography.bodyMedium).lineLimit(2) }
          if nonblank(journalItemActivityLine(summary)) != nil { Text(journalItemActivityLine(summary)).loopText(AppBookRowDefaults.lineStyle) }
          if let item = summary.catalogItem, let onOpen {
            AppButton(kind: .tonal, height: AppLayout.dialogButtonHeight, action: { onOpen(item) }) {
              HStack(spacing: AppLayout.headingGap) { AppIcon(.MenuBook, size: AppLayout.smallIcon); Text("Open in library") }
            }.padding(.top, AppLayout.headingGap)
          }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, AppLayout.smallGap)
      }
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        HStack {
          AppSheetLabel("Your rating", horizontalInset: .zero)
          Spacer(minLength: .zero)
          AppTextButton("Clear rating", enabled: owner.rating.selectedRating != nil) { owner.rating.select(nil) }
        }
        JournalRatingEditor(state: owner.rating)
      }
      AppTextField("Review", value: $review.reviewText, placeholder: "Write a review",
        supportingText: journalReviewHint(summary.item.sourceType), labelBackground: reviewBackground,
        onFocusChanged: { focused in if !focused { owner.saveNote() } }, minLines: 3)
      if !summary.sessions.isEmpty {
        VStack(alignment: .leading, spacing: AppLayout.smallGap) {
          AppSheetLabel("Sessions", value: formatJournalCount(summary.sessions.count), horizontalInset: .zero)
          ForEach(Array(summary.sessions.sorted { $0.startedAtEpochMillis > $1.startedAtEpochMillis }.prefix(20)).map { (key: textKey($0.id), value: $0) }, id: \.key) { _, session in
          HStack {
            Text(journalDateText(session.startedAtEpochMillis, "EEE d MMM", .current) + " · " + formatJournalTime(session.startedAtEpochMillis))
            Spacer()
            Text([session.positivePageDelta() > 0 ? counted(session.positivePageDelta(), "page") : nil, session.durationMillis > 0 ? journalOverviewDuration(session.durationMillis) : nil].compactMap { $0 }.joined(separator: " · "))
          }.appTextStyle(DesignTokens.Typography.bodyMedium).monospacedDigit().padding(.vertical, AppLayout.headingGap)
          }
          if summary.sessions.count > 20 { AppBookRowLine("and \(summary.sessions.count - 20) earlier") }
        }
      }
      AppButton("Remove from journal", kind: .destructiveText, height: AppLayout.menuItemHeight,
                horizontalPadding: .zero, action: onRemove)
    }.padding(.horizontal, AppLayout.inset).padding(.bottom, JournalSheetDefaults.bottom)
      .onChange(of: summary) { _, value in owner.update(value, onSave: onSave) }
      .onDisappear { owner.saveNote() }
  }
}

@MainActor @Observable final class JournalItemPageState {
  private(set) var summary: JournalItemSummary
  let review: JournalReviewOwner
  let rating: JournalRatingEditorState
  private var onSave: (JournalItemRef, Int?, String) -> Void
  init(summary: JournalItemSummary, onSave: @escaping (JournalItemRef, Int?, String) -> Void) {
    self.summary = summary; self.onSave = onSave
    review = JournalReviewOwner(itemId: summary.item.itemId, initialRating: summary.entry?.rating, initialReviewText: summary.entry?.reviewText ?? "")
    rating = JournalRatingEditorState(selectedRating: summary.entry?.rating)
    rating.onSelected = { [weak self] value in self?.selectRating(value) }
  }
  func update(_ summary: JournalItemSummary, onSave: @escaping (JournalItemRef, Int?, String) -> Void) {
    self.summary = summary; self.onSave = onSave
    review.update(itemId: summary.item.itemId, initialRating: summary.entry?.rating, initialReviewText: summary.entry?.reviewText ?? "")
    rating.updateSelected(review.state.selectedRating)
  }
  func selectRating(_ value: Int?) {
    review.state.selectedRating = value
    rating.updateSelected(value)
    onSave(summary.item, value, trimmed(review.state.reviewText))
  }
  func saveNote() {
    if review.state.editedText, textKey(trimmed(review.state.reviewText)) != textKey(trimmed(summary.entry?.reviewText ?? "")) {
      onSave(summary.item, review.state.selectedRating, trimmed(review.state.reviewText))
    }
  }
}
func journalItemActivityLine(_ summary: JournalItemSummary) -> String {
  [summary.finishedAtEpochMillis.map { "Finished \(formatShortDate($0))" },
    summary.sessionCount > 0 ? counted(summary.sessionCount, "session") : nil,
    summary.totalReadingTimeMillis > 0 ? formatJournalMinutes(summary.totalReadingTimeMillis) : nil]
    .compactMap { $0 }.joined(separator: " · ")
}
