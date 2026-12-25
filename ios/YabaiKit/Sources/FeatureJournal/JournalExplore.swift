import CoreModel
import SwiftUI
import YabaiUI

struct JournalReadingTimePage: View {
  let state: JournalScreenState
  var body: some View {
    let reading = state.reading
    let all = reading.read + reading.opened
    let total = all.reduce(Int64.zero) { $0 + $1.readingMillis }
    let books = reading.read.filter { $0.summary.item.itemKind == .BOOK }
    let comics = reading.read.filter { $0.summary.item.itemKind == .COMIC }
    let split = !books.isEmpty && !comics.isEmpty
    LazyVStack(alignment: .leading, spacing: AppLayout.headingGap) {
      JournalPageTitle("What you read", summary: nil)
      if total > 0 { Text(journalOverviewDuration(total)).loopText(AppMaterialTypography.headlineLarge) }
      section(split ? "Books" : nil, books, all: all, total: total)
      section(split ? "Comics" : nil, comics, all: all, total: total)
      section("Opened for a minute or two", reading.opened, all: [], total: 0)
    }.padding([.horizontal, .bottom], AppLayout.inset)
  }

  @ViewBuilder private func section(_ title: String?, _ rows: [JournalReadItem], all: [JournalReadItem], total: Int64) -> some View {
    if let first = rows.first, let title {
      let subtotal = all.filter { $0.summary.item.itemKind == first.summary.item.itemKind }.reduce(Int64.zero) { $0 + $1.readingMillis }
      HStack {
        Text(title).loopText(LoopType.section)
        Spacer()
        if subtotal > 0 { Text(journalOverviewDuration(subtotal)).loopText(LoopType.action).monospacedDigit() }
      }.padding(.top, AppLayout.headingGap)
      if subtotal > 0 && total > 0 { AppProgressBar(fraction: Double(subtotal) / Double(total)) }
    }
    ForEach(rows.map { (key: textKey($0.summary.item.itemId), row: $0) }, id: \.key) { _, row in
      JournalSheetBookRow(summary: row.summary, line: row.browserLine(withTime: false, timeZone: state.time.timeZone),
                          showRate: false, duration: row.amount) { state.openItem(row.summary.item.itemId) }
      AppDivider()
    }
  }
}

extension JournalItemRef {
  var stackLabel: String {
    [displayTitle, displaySubtitle].compactMap { $0 }.joined(separator: ", ")
  }
}

struct JournalRatingStacks: View {
  @Environment(\.loopColors) private var colors
  let state: JournalScreenState
  var body: some View {
    let rows = state.overview.browserTitles(reading: state.reading, waitingOnly: nil)
    let ratings = Dictionary(grouping: rows, by: { $0.summary.entry?.rating })
    let scores = ratings.keys.compactMap { $0 }.sorted(by: >)
    LazyVStack(alignment: .leading, spacing: AppLayout.gridGap) {
      JournalPageTitle("Ratings", summary: nil)
      if let model = state.ratings, model.count > 0 {
        Text("\(formatJournalAverage(model.average)) ★ Average").loopText(AppMaterialTypography.headlineLarge)
      }
      ForEach(scores, id: \.self) { score in
        let titles = ratings[score] ?? []
        AppDivider()
        HStack(spacing: AppLayout.gridGap) {
          Text("\(journalRatingValueLabel(score)) ★").loopText(LoopType.action)
            .monospacedDigit().fixedSize()
          ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: AppLayout.smallGap) {
              ForEach(titles.map { (key: textKey($0.summary.item.itemId), value: $0) }, id: \.key) { _, title in
                let book = title.summary
                AppCoverButton(book.item.stackLabel, action: { state.openItem(book.item.itemId) }) {
                  JournalCoverArt(item: book.item, catalogItem: book.catalogItem)
                    .frame(width: 44, height: 66)
                }
              }
            }
          }.frame(height: 66)
          Text(String(titles.count)).loopText(LoopType.action)
        }
      }
    }.foregroundStyle(colors.onBackground)
      .padding(.horizontal, AppLayout.inset)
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
