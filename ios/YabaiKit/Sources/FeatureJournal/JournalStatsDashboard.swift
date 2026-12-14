import SwiftUI
import YabaiUI

struct JournalPanel<Content: View>: View {
  let title: String; let summary: String?; let action: (() -> Void)?; let content: Content
  init(_ title: String, summary: String? = nil, onSeeAll: (() -> Void)? = nil, @ViewBuilder content: () -> Content) {
    self.title = title; self.summary = summary; action = onSeeAll; self.content = content()
  }
  var body: some View {
    AppPanel {
      VStack(alignment: .leading, spacing: AppLayout.sheetLabelTop) {
        JournalSectionHeader(title: title, summary: summary, onSeeAll: action)
        content
      }.padding(AppLayout.inset).frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
struct JournalSectionHeader: View {
  let title: String; let summary: String?; var onSeeAll: (() -> Void)? = nil
  var body: some View {
    HStack {
      VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
        Text(title).appTextStyle(AppJournalTypography.panelHeading).accessibilityAddTraits(.isHeader)
        if let summary, nonblank(summary) != nil { AppBookRowLine(summary, maxLines: 2) }
      }.frame(maxWidth: .infinity, alignment: .leading)
      if let onSeeAll { AppTextButton("See all", action: onSeeAll) }
    }
  }
}
struct JournalSummaryPanel: View {
  let overview: JournalPeriodOverview; let now: Int64; let loading: Bool
  var timeZone: TimeZone = .current
  private struct Figure { let value: String; let label: String; let line: String? }
  var body: some View {
    let summary = overview.summary(now, loading: loading, timeZone: timeZone)
    let figures = figures(summary)
    let count = figures.count + (summary.bookMillis + summary.comicMillis > 0 ? 1 : 0)
    AppPanel {
      VStack(spacing: .zero) {
        ForEach(0..<((count + 1) / 2), id: \.self) { row in
          if row > 0 { AppJournalHairline() }
          HStack(alignment: .top, spacing: .zero) {
            ForEach((row * 2)..<min(count, row * 2 + 2), id: \.self) { index in
              Group {
                if figures.indices.contains(index) { figure(figures[index]) }
                else { mix(summary) }
              }.padding(.horizontal, AppLayout.gutter).padding(.vertical, AppLayout.controlInset)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .overlay(alignment: .leading) { if index % 2 == 1 { AppJournalHairline(vertical: true) } }
            }
          }.fixedSize(horizontal: false, vertical: true)
        }
      }.padding(.vertical, AppLayout.inset)
    }
  }
  private func figures(_ summary: JournalSummary) -> [Figure] {
    var result: [Figure] = []
    if summary.readingMillis > 0 { result.append(.init(value: formatJournalReadingTime(summary.readingMillis), label: "Reading time", line: summary.paceLine())) }
    result.append(.init(value: counted(summary.readingDays, "day"), label: "You read", line: summary.daysLine(overview.period, timeZone: timeZone)))
    if summary.pages > 0 { result.append(.init(value: formatJournalCount(summary.pages), label: "Pages", line: summary.pagesLine())) }
    result.append(.init(value: String(summary.finished), label: "Finished", line: summary.finishedLine()))
    return result
  }
  private func figure(_ value: Figure) -> some View {
    VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
      AppJournalFigure(value.value)
      Text(value.label).appTextStyle(AppJournalTypography.figureLabel).lineLimit(1)
      if let line = value.line { AppBookRowLine(line, maxLines: 2) }
    }.accessibilityElement(children: .combine)
  }
  private func mix(_ summary: JournalSummary) -> some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      Text("Books and comics").appTextStyle(AppJournalTypography.figureLabel).padding(.top, AppLayout.smallGap)
      AppJournalSplitBar(books: summary.bookMillis, comics: summary.comicMillis)
      VStack(alignment: .leading, spacing: .zero) {
        if summary.bookMillis > 0 { legend("Books", summary.bookMillis) }
        if summary.comicMillis > 0 { legend("Comics", summary.comicMillis) }
      }
    }.accessibilityElement(children: .combine)
  }
  private func legend(_ kind: String, _ millis: Int64) -> some View {
    HStack(spacing: AppLayout.smallGap) {
      Text(kind).fontWeight(.semibold)
      AppBookRowLine(formatJournalMinutes(millis))
    }.appTextStyle(AppBookRowDefaults.lineStyle).monospacedDigit()
  }
}

/// The chart's labels and highlights are resolved together, including first-wins ties.
struct JournalChartData {
  let title: String; let summary: String; let values: [Double]; let labels: [String?]
  let highlighted: [Bool]; let highlightColor: AppColorToken; let gap: CGFloat; let description: String
  static func time(_ overview: JournalPeriodOverview) -> Self? {
    let buckets = overview.averageReadingTimeBuckets
    guard buckets.contains(where: { $0.totalMillis > 0 }) else { return nil }
    if overview.period == .MONTH {
      let window = journalReadingHours(buckets), line = journalReadingHoursLabel(buckets)
      return .init(title: "When you read", summary: line, values: buckets.map { Double($0.totalMillis) },
        labels: buckets.map { $0.key % 6 == 0 ? $0.label : nil },
        highlighted: buckets.map { bucket in window.map { (bucket.key - $0.0 + 24) % 24 < $0.1 } ?? false },
        highlightColor: .tertiary, gap: AppLayout.smallGap, description: "Reading by hour of the day. \(line)")
    }
    guard let busiest = journalBusiestMonth(buckets) else { return nil }
    return .init(title: "Reading time by month", summary: "Most in \(longMonthName(busiest))", values: buckets.map { Double($0.totalMillis) },
      labels: buckets.map(\.label), highlighted: buckets.map { $0.key == busiest }, highlightColor: .primary,
      gap: AppLayout.headingGap, description: "Reading time by month, most in \(longMonthName(busiest))")
  }
  static func pages(_ overview: JournalPeriodOverview, timeZone: TimeZone = .current) -> Self? {
    let bars = overview.pagesBars(timeZone: timeZone)
    guard let maximum = bars.map(\.pages).max(), maximum > 0, let index = bars.firstIndex(where: { $0.pages == maximum }) else { return nil }
    let month = overview.period == .MONTH, busiest = bars[index]
    let title = month ? "Pages per day" : "Pages per month"
    let line = "Most \(month ? "on" : "in") \(busiest.name): \(counted(busiest.pages, "page"))"
    return .init(title: title, summary: line, values: bars.map { Double($0.pages) },
      labels: bars.enumerated().map { !month || $0.offset % 7 == 0 ? $0.element.label : nil },
      highlighted: bars.indices.map { $0 == index }, highlightColor: .primary,
      gap: month ? JournalChartDefaults.monthPageGap : AppLayout.headingGap, description: "\(title). \(line)")
  }
}
private enum JournalChartDefaults { static let monthPageGap: CGFloat = 3 }
struct JournalCharts: View {
  let overview: JournalPeriodOverview
  var timeZone: TimeZone = .current
  var body: some View {
    if let chart = JournalChartData.time(overview) { panel(chart) }
    if let chart = JournalChartData.pages(overview, timeZone: timeZone) { panel(chart) }
  }
  private func panel(_ chart: JournalChartData) -> some View {
    JournalPanel(chart.title, summary: chart.summary) {
      AppJournalBarChart(values: chart.values, labels: chart.labels, highlighted: chart.highlighted,
        highlightColor: chart.highlightColor, gap: chart.gap, description: chart.description)
    }
  }
}
