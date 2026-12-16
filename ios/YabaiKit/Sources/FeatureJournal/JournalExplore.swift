import CoreModel
import SwiftUI
import YabaiUI

struct JournalExploreActions: View {
  let state: JournalScreenState
  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: .zero) {
        if (state.reading.read + state.reading.opened).contains(where: { $0.readingMillis > 0 }) {
          AppTextButton("Time by title") { state.pages = [.readingTime] }
        }
        if state.overview.allRatingsSummary() != nil {
          AppTextButton("Stacks") { state.pages = [.stacks] }
        }
        if let first = journalMostReadGroups(state.overview.topFacets, state.overview.mediaByItemId()).first {
          AppTextButton("By category") { state.pages = [.allNames(first)] }
        }
      }
    }
  }
}

struct JournalReadingTimePage: View {
  let state: JournalScreenState
  var body: some View {
    let rows = (state.reading.read + state.reading.opened).filter { $0.readingMillis > 0 }
      .sorted { $0.readingMillis > $1.readingMillis }
    let total = rows.reduce(Int64.zero) { $0 + $1.readingMillis }
    LazyVStack(alignment: .leading, spacing: AppLayout.headingGap) {
      JournalPageTitle("Reading time", summary: nil)
      Text(journalOverviewDuration(total)).loopText(LoopReadingLayout.title).monospacedDigit()
      section("Books", rows.filter { $0.summary.item.itemKind == .BOOK }, total: total)
      section("Comics", rows.filter { $0.summary.item.itemKind == .COMIC }, total: total)
    }.padding(AppLayout.inset)
  }
  @ViewBuilder private func section(_ title: String, _ rows: [JournalReadItem], total: Int64) -> some View {
    if !rows.isEmpty {
      let subtotal = rows.reduce(Int64.zero) { $0 + $1.readingMillis }
      HStack {
        Text(title).loopText(LoopType.section)
        Spacer()
        Text(journalOverviewDuration(subtotal)).loopText(LoopType.action).monospacedDigit()
      }.padding(.top, AppLayout.headingGap)
      AppProgressBar(fraction: Double(subtotal) / Double(total))
      ForEach(rows, id: \.summary.item.itemId) { row in
        JournalSheetBookRow(summary: row.summary, line: row.summary.item.format.rawValue, showRate: false,
          duration: journalOverviewDuration(row.readingMillis)) { state.openItem(row.summary.item.itemId) }
        AppDivider()
      }
    }
  }
}

struct JournalRatingStacks: View {
  @Environment(\.loopColors) private var colors
  let state: JournalScreenState
  var body: some View {
    let rows = state.overview.browserTitles(reading: state.reading, waitingOnly: nil)
    let ratings = Dictionary(grouping: rows, by: { $0.summary.entry?.rating })
    let scores = ratings.keys.compactMap { $0 }.sorted(by: >)
    VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      HStack {
        Text("Ratings").loopText(LoopType.section).accessibilityAddTraits(.isHeader)
        Spacer()
        AppTextButton("\(rows.count) rated", contentColor: colors.onBackground) { state.pages = [.ratings] }
          .accessibilityLabel("See all, Ratings")
      }
      if let summary = state.overview.allRatingsSummary() {
        HStack(alignment: .lastTextBaseline, spacing: AppLayout.headingGap) {
          Text(formatJournalAverage(summary.average)).loopText(LoopReadingLayout.title)
            .monospacedDigit().foregroundStyle(colors.journalPeak)
          AppIcon(.Star, size: AppLayout.smallIcon)
          Text("Average").loopText(LoopType.action)
        }.accessibilityElement(children: .combine)
      }
      ForEach(scores, id: \.self) { score in
        let titles = ratings[score] ?? []
        AppDivider()
        HStack(spacing: AppLayout.gridGap) {
          Text("\(journalRatingValueLabel(score)) ★").loopText(LoopType.action)
            .monospacedDigit().fixedSize()
          ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: AppLayout.smallGap) {
              ForEach(titles, id: \.summary.item.itemId) { title in
                let book = title.summary
                AppCoverButton(book.item.itemTitle, action: { state.openItem(book.item.itemId) }) {
                  JournalCoverArt(item: book.item, catalogItem: book.catalogItem)
                    .frame(width: 44, height: 66)
                }
              }
            }
          }.frame(height: 66)
          Text(String(titles.count)).loopText(LoopType.action)
        }
      }
    }.padding(AppLayout.inset)
      .foregroundStyle(colors.onBackground)
      .background {
        LinearGradient(colors: [colors.journalHourBase.opacity(colors.highContrast ? 0.12 : 0.38), colors.raised],
                       startPoint: .topTrailing, endPoint: .bottomLeading)
          .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl))
      }
      .padding(.horizontal, state.pages.last == .stacks ? AppLayout.inset : .zero)
  }
}

struct JournalHistoryConfirmation: View {
  let cancel: () -> Void
  let remove: () -> Void
  var body: some View {
    AppDialogCard("Remove this history?", content: {
      Text("This removes its rating, review and reading history from this device. Ratings and reviews on your server stay.")
    }, actions: {
      AppDialogDismissButton("Cancel", onClick: cancel)
      AppDialogConfirmButton("Remove", destructive: true, onClick: remove)
    })
  }
}
