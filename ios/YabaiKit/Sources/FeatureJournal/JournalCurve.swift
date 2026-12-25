import SwiftUI
import YabaiUI

func journalCurvePoints(_ values: [Int64], last: Int, width: CGFloat, top: CGFloat, bottom: CGFloat) -> [CGPoint] {
    let peak = CGFloat(max(1, values.max() ?? 0))
    let slot = width / CGFloat(max(1, values.count))
    return values.enumerated().prefix { $0.offset <= last }.map { index, value in
        CGPoint(x: slot * (CGFloat(index) + 0.5), y: bottom - (bottom - top) * CGFloat(value) / peak)
    }
}

struct JournalChartData {
    let title, summary: String
    let values: [Int64]
    let labels: [String?]

    static func time(_ overview: JournalPeriodOverview) -> Self? {
        let buckets = overview.averageReadingTimeBuckets
        guard overview.period == .YEAR, let index = journalBusiestMonth(buckets),
              let most = buckets.first(where: { $0.key == index }) else { return nil }
        return .init(title: "Reading time by month",
                     summary: "Most in \(longMonthName(index)) · \(journalOverviewDuration(most.totalMillis))",
                     values: buckets.map(\.totalMillis), labels: buckets.map { String($0.label.prefix(1)) })
    }

    static func pages(_ overview: JournalPeriodOverview, timeZone: TimeZone) -> Self? {
        let bars = overview.pagesBars(timeZone: timeZone)
        guard let most = bars.max(by: { $0.pages < $1.pages }), most.pages > 0 else { return nil }
        let month = overview.period == .MONTH
        return .init(title: month ? "Pages per day" : "Pages per month",
                     summary: "Most \(month ? "on" : "in") \(most.name) · \(counted(most.pages, "page"))",
                     values: bars.map { Int64($0.pages) },
                     labels: bars.enumerated().map { index, bar in
                         month ? (index % 7 == 0 ? bar.label : nil) : String(bar.label.prefix(1))
                     })
    }
}

struct JournalCurvePanel: View {
    let state: JournalScreenState
    let pages: Bool
    @State private var details = false

    var body: some View {
        let overview = state.overview
        if let chart = pages ? state.pagesChart : state.monthsChart {
            let last = overview.lastBar(state.time.now, timeZone: state.time.timeZone)
            AppJournalPanel(pages ? .pages : .timeByMonth) { colors in
                let summary = pages ? state.summary : nil
                let line = [chart.summary, summary?.pagesLine()].compactMap { $0 }.joined(separator: "\n")
                JournalHeading(title: pages ? (summary?.pages == 1 ? "page" : "pages") : "Time by month",
                               value: summary.map { formatJournalCount($0.pages) }, line: line) {
                    JournalLink(text: "Details", label: "Details, \(chart.title)") { details = true }
                }
                VStack(spacing: AppLayout.headingGap) {
                    curve(chart.values, last: last, color: colors.action)
                    HStack(spacing: .zero) {
                        ForEach(Array(chart.labels.enumerated()), id: \.offset) { index, label in
                            Rectangle().fill(colors.muted.opacity(0))
                                .overlay {
                                    Text(label ?? "").appTextStyle(AppMaterialTypography.labelSmall)
                                        .foregroundStyle(index > last ? (colors.highContrast ? colors.onBackground.opacity(0.7) : LoopLight.Panel.futureInk) : colors.muted).fixedSize()
                                }
                        }
                    }.frame(height: AppMaterialTypography.labelSmall.lineHeight)
                }.padding(.top, AppLayout.gridGap)
                    .accessibilityElement(children: .ignore).accessibilityLabel("\(chart.title). \(chart.summary)")
            }.journalBreakdown(isPresented: $details, title: chart.title,
                               rows: pages ? state.pagesBreakdown : state.timeBreakdown)
        }
    }

    private func curve(_ values: [Int64], last: Int, color: Color) -> some View {
        Canvas { context, size in
            let points = journalCurvePoints(values, last: last, width: size.width, top: 5, bottom: size.height - 2)
            guard let first = points.first, let end = points.last else { return }
            var line = Path()
            line.move(to: first)
            // Level tangents at each sample keep the segment within its endpoints.
            for (a, b) in zip(points, points.dropFirst()) {
                let x = (a.x + b.x) / 2
                line.addCurve(to: b, control1: CGPoint(x: x, y: a.y), control2: CGPoint(x: x, y: b.y))
            }
            var area = line
            area.addLine(to: CGPoint(x: end.x, y: size.height))
            area.addLine(to: CGPoint(x: first.x, y: size.height))
            area.closeSubpath()
            context.fill(area, with: .linearGradient(Gradient(colors: [color.opacity(0.5), color.opacity(0)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            let peak = values.max()
            for (point, value) in zip(points, values) where value > 0 {
                let r: CGFloat = value == peak ? 5 : 2.5
                context.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)),
                             with: .color(color))
            }
        }.frame(height: AppJournalMetrics.curve)
    }
}
