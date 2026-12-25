import CoreModel
import Foundation
import SwiftUI
import YabaiUI

extension JournalPeriodOverview {
    /// Keep the native finished order and use the Journal's existing period-scoped time computation.
    func browserTitles(reading: JournalWhatYouRead, waitingOnly: Bool?) -> [JournalReadItem] {
        let all = reading.read + reading.opened
        guard let waitingOnly else {
            return all.filter { $0.summary.entry?.rating != nil }
                .sorted { ($0.summary.entry?.rating ?? 0) > ($1.summary.entry?.rating ?? 0) }
        }
        let byID = Dictionary(uniqueKeysWithValues: all.map { (textKey($0.summary.item.itemId), $0) })
        let items = waitingOnly ? finishedItemsNeedingRating(self) : finishedItems
        return items.compactMap { byID[textKey($0.item.itemId)] }
    }
}

extension JournalReadItem {
    func browserLine(withTime: Bool = true, timeZone: TimeZone) -> String {
        [
            withTime && readingMillis > 0 ? formatJournalMinutes(readingMillis) : nil,
            readingDays > 0 ? counted(readingDays, "day") : nil,
            finishedAtEpochMillis.map { "Finished \(formatShortDate($0, timeZone: timeZone))" },
        ].compactMap { $0 }.joined(separator: " · ")
    }
}

struct JournalTitleBrowser: View {
    let waitingOnly: Bool?
    let titles: [JournalReadItem]
    let timeZone: TimeZone
    let select: (Bool) -> Void
    let open: (String) -> Void

    var body: some View {
        LazyVStack(alignment: .leading, spacing: AppLayout.headingGap) {
            JournalPageTitle(waitingOnly == nil ? "Ratings" : "Finished", summary: nil)
            if let waitingOnly {
                HStack(spacing: AppLayout.gridGap) {
                    LoopViewTab("Finished", selected: !waitingOnly) { select(false) }
                    LoopViewTab("Waiting for a rating", selected: waitingOnly) { select(true) }
                }
            }
            if titles.isEmpty {
                Text(waitingOnly == true ? "All caught up" : "No titles in this period").loopText(LoopType.action)
            }
            ForEach(titles.map { (key: textKey($0.summary.item.itemId), value: $0) }, id: \.key) { _, item in
                JournalSheetBookRow(summary: item.summary, line: item.browserLine(timeZone: timeZone),
                                    showRate: true) { open(item.summary.item.itemId) }
            }
        }.padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.contentBottom)
    }
}

public func finishedItemsNeedingRating(_ overview: JournalPeriodOverview) -> [JournalItemSummary] {
  overview.finishedItems.filter { $0.entry?.rating == nil }
}
