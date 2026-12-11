import SwiftUI
import YabaiUI

extension JournalReadItem {
  var amount: String? { readingMillis > 0 ? formatJournalMinutes(readingMillis) : pages > 0 ? counted(pages, "page") : nil }
  var details: String {
    [summary.item.displaySubtitle, (summary.catalogItem?.kind ?? summary.item.itemKind) == .BOOK ? "Book" : "Comic"].compactMap { $0 }.joined(separator: " · ")
  }
}
struct JournalWhatYouReadPanel: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.appTheme) private var theme
  let state: JournalScreenState
  let open: (String) -> Void
  var body: some View {
    JournalPanel("What you read", summary: "Longest first") {
      if state.snapshot.booksLoading { AppJournalReadPlaceholders() }
      else {
        VStack(spacing: .zero) {
          ForEach(Array(state.shownReading.enumerated()).map { (key: textKey($0.element.summary.item.itemId), index: $0.offset, value: $0.element) }, id: \.key) { _, index, item in
            if index > 0 { AppDivider(color: .onSurface, alpha: 0.07) }
            ReadItemRow(item: item, longest: state.reading.read.map(\.readingMillis).max() ?? 0, timeZone: state.time.timeZone) { open(item.summary.item.itemId) }
          }
          if state.reading.read.count > 6 { AppTextButton(state.saved.showAll ? "Show fewer" : "Show all \(state.reading.read.count)") { state.toggleAll() }.frame(maxWidth: .infinity, alignment: .leading) }
          if !state.reading.opened.isEmpty {
            if !state.shownReading.isEmpty { AppDivider(color: .onSurface, alpha: 0.07) }
            AppCoverButton(state.saved.showOpened ? "Hide" : "Show", action: state.toggleOpened) {
              HStack(spacing: AppBookRowDefaults.coverGap) {
                AppIcon(.KeyboardArrowRight).rotationEffect(.degrees(state.saved.showOpened ? 270 : 90)).frame(width: AppBookRowDefaults.coverWidth)
                Text(openedText).appTextStyle(AppBookRowDefaults.lineStyle).lineLimit(state.saved.showOpened ? 1 : 2).frame(maxWidth: .infinity, alignment: .leading)
              }.padding(.vertical, AppLayout.controlInset)
            }.accessibilityValue(openedLabel)
            if state.saved.showOpened {
              ForEach(state.reading.opened.map { (key: textKey($0.summary.item.itemId), value: $0) }, id: \.key) { _, item in
                AppJournalOpenedRow(item.summary.item.displayTitle, amount: item.amount, action: { open(item.summary.item.itemId) }) {
                  JournalCoverArt(item: item.summary.item, catalogItem: item.summary.catalogItem)
                }
              }
            }
          }
        }
      }
    }.animation(reduceMotion ? nil : AppMotion.spatial, value: state.saved.showAll)
      .animation(reduceMotion ? nil : AppMotion.spatial, value: state.saved.showOpened)
  }
  private var openedText: AttributedString {
    var prefix = AttributedString("Opened for a minute or two: ")
    prefix.inlinePresentationIntent = .stronglyEmphasized
    prefix.foregroundColor = theme.colors.onSurface.color
    var names = AttributedString(openedNames)
    names.foregroundColor = theme.colors.onSurfaceVariant.color
    return prefix + names
  }
  private var openedLabel: String { "Opened for a minute or two: " + openedNames }
  private var openedNames: String {
    let items = state.reading.opened
    return items.prefix(4).map { $0.summary.item.displayTitle }.joined(separator: ", ") + (items.count > 4 ? " and \(items.count - 4) more" : "")
  }
}
private struct ReadItemRow: View {
  let item: JournalReadItem; let longest: Int64; let timeZone: TimeZone; let open: () -> Void
  var body: some View {
    AppBookRow(item.summary.item.displayTitle, onClick: open, cover: {
      JournalCoverArt(item: item.summary.item, catalogItem: item.summary.catalogItem)
    }, supporting: {
      Group {
        if let finished = item.finishedAtEpochMillis { AppJournalFinishedBadge("Finished \(formatShortDate(finished, timeZone: timeZone))") }
        else { AppBookRowLine(item.details) }
      }.padding(.top, AppLayout.tinyGap)
      if longest > 0 && item.readingMillis > 0 {
        AppProgressBar(fraction: Double(item.readingMillis) / Double(longest), trackColor: .surfaceContainerHigh).padding(.top, AppLayout.headingGap)
      }
    }, trailing: {
      VStack(alignment: .trailing, spacing: AppLayout.smallGap) {
        if let amount = item.amount { Text(amount).appTextStyle(AppBookRowDefaults.titleStyle).monospacedDigit().lineLimit(1) }
        if item.needsRating { AppButton("Rate", kind: .tonal, height: JournalReadDefaults.rateHeight, action: open) }
        else if item.readingDays > 0 { Text("on \(counted(item.readingDays, "day"))").appTextStyle(AppJournalTypography.smallLine).lineLimit(1) }
      }.frame(minWidth: JournalReadDefaults.amountWidth, alignment: .trailing)
    })
  }
}
private enum JournalReadDefaults { static let rateHeight: CGFloat = 34; static let amountWidth: CGFloat = 72 }
