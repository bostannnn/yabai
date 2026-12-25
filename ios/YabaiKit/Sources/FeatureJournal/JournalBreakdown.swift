import CoreModel
import SwiftUI
import YabaiUI

struct JournalValue {
    let label: String
    let amount: Int64
    var open: (() -> Void)? = nil
}

struct JournalBreakdown {
    let rows: [JournalValue]
    let pages: Bool
    let peak: Int64
    let periodTitle: String?
    init(_ rows: [JournalValue], pages: Bool = false, periodTitle: String? = nil) {
        self.rows = rows
        self.pages = pages
        self.periodTitle = periodTitle
        peak = rows.map(\.amount).max() ?? 0
    }

    var listed: [JournalValue] { rows.filter { $0.amount > 0 } }
    var total: String { format(rows.reduce(0) { $0 + $1.amount }) }
    func format(_ value: Int64) -> String {
        pages ? counted(Int(Int32(truncatingIfNeeded: value)), "page") : journalOverviewDuration(value)
    }

    func fraction(_ row: JournalValue) -> Double {
        peak == 0 ? 0 : Double(row.amount) / Double(peak)
    }
}

struct JournalBreakdownRows: View {
    @Environment(\.loopColors) private var colors
    let data: JournalBreakdown
    let choose: (@escaping () -> Void) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            if let period = data.periodTitle {
                Text(period).loopText(LoopType.caption).foregroundStyle(colors.action)
                    .padding(.bottom, AppLayout.headingGap)
            }
            Text(data.total).loopText(LoopReadingLayout.title).monospacedDigit()
                .foregroundStyle(colors.onBackground)
                .accessibilityIdentifier("journal-breakdown-total")
            AppJournalBarChart(values: data.rows.map { Double($0.amount) },
                highlighted: data.rows.map { $0.amount == data.peak },
                gap: AppLayout.smallGap, description: data.total)
                .padding(.vertical, AppLayout.gridGap)
                .accessibilityHidden(true)
            ForEach(Array(data.listed.enumerated()), id: \.offset) { _, row in
                let peak = row.amount > 0 && row.amount == data.peak
                let label = peak ? "Peak · \(row.label)" : row.label
                let value = data.format(row.amount)
                let line = VStack(spacing: AppLayout.headingGap) {
                    HStack {
                        Text(label).loopText(LoopType.caption).frame(maxWidth: .infinity, alignment: .leading)
                        Text(value).monospacedDigit().loopText(LoopType.action)
                            .foregroundStyle(peak ? colors.highlight : colors.onBackground)
                        if row.open != nil { AppIcon(.KeyboardArrowRight).foregroundStyle(colors.muted) }
                    }
                    Capsule().fill(colors.hair).frame(height: AppLayout.progressHeight)
                        .overlay(alignment: .leading) {
                            GeometryReader { proxy in
                                Capsule().fill(peak ? colors.highlight : colors.action)
                                    .frame(width: proxy.size.width * data.fraction(row))
                            }
                        }.accessibilityHidden(true)
                }.padding(.vertical, AppLayout.headingGap)
                    .frame(minHeight: AppLayout.iconTouchSize)
                    .foregroundStyle(colors.onBackground)
                if let open = row.open {
                    AppCoverButton(label + ", " + value, action: { choose(open) }) { line }
                } else {
                    line.accessibilityElement(children: .combine)
                }
            }
        }.padding(.horizontal, AppLayout.inset)
    }
}

@MainActor extension JournalScreenState {
    func openChartMonth(_ month: Int) {
        guard period == .YEAR,
              let date = calendarIn(time.timeZone).date(byAdding: .month, value: month, to: journalDate(selected))
        else { return }
        selectYear(false)
        select(journalMillis(date))
    }

    func timeBreakdown() -> JournalBreakdown {
        FeatureJournal.timeBreakdown(overview.averageReadingTimeBuckets, year: title, openMonth: openChartMonth)
    }

    func pagesBreakdown() -> JournalBreakdown {
        let bars = overview.pagesBars(timeZone: time.timeZone)
        let days = period == .MONTH ? Dictionary(overview.activityDays.map { ($0.dayOfMonth, $0) }, uniquingKeysWith: { _, last in last }) : [:]
        return JournalBreakdown(bars.enumerated().map { index, bar in
            var action: (() -> Void)?
            if bar.pages > 0 {
                if period == .YEAR { action = { self.openChartMonth(index) } }
                else if let day = days[index + 1] { action = { self.openDay(day) } }
            }
            return JournalValue(label: bar.name, amount: Int64(bar.pages), open: action)
        }, pages: true, periodTitle: title)
    }
}

func timeBreakdown(_ buckets: [JournalTimeBucket], year: String, openMonth: @escaping (Int) -> Void) -> JournalBreakdown {
    JournalBreakdown(buckets.map { bucket in
        let action: (() -> Void)? = bucket.totalMillis > 0 ? { openMonth(bucket.key) } : nil
        return JournalValue(label: longMonthName(bucket.key), amount: bucket.totalMillis, open: action)
    }, periodTitle: year)
}
