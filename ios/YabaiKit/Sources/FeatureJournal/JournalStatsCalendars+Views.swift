import Foundation
import SwiftUI
import YabaiUI

public struct JournalCalendarCell: Hashable, Sendable {
  public let localDayKey: Int
  public let dayOfMonth: Int
}
struct JournalCalendarData {
  let daysByKey: [Int: JournalActivityDay]
  let maxValue: Int
  let months: [[JournalCalendarCell?]]
  init(_ overview: JournalPeriodOverview, timeZone: TimeZone) {
    let calendar = calendarIn(timeZone)
    let start = journalDate(overview.periodStartEpochMillis)
    months = (0..<(overview.period == .YEAR ? 12 : 1)).map { month in
      guard let date = calendar.date(byAdding: .month, value: month, to: start) else { return [] }
      return journalMonthCells(journalMillis(date), timeZone: timeZone)
    }
    daysByKey = Dictionary(overview.activityDays.map { ($0.localDayKey, $0) }, uniquingKeysWith: { _, last in last })
    maxValue = overview.activityDays.map(\.heatValue).max() ?? 0
  }
  func activity(_ key: Int) -> JournalActivityDay? {
    guard let day = daysByKey[key], day.heatValue > 0 else { return nil }
    return day
  }
}
public func journalMonthCells(_ start: Int64, timeZone: TimeZone = .current) -> [JournalCalendarCell?] {
  let c = calendarIn(timeZone)
  let first = journalDate(periodBounds(period: .MONTH, nowEpochMillis: start, timeZone: timeZone).0)
  let blanks = (c.component(.weekday, from: first) + 5) % 7
  var cells: [JournalCalendarCell?] = Array(repeating: nil, count: blanks)
  for number in c.range(of: .day, in: .month, for: first) ?? 1..<1 {
    if let date = c.date(byAdding: .day, value: number - 1, to: first) {
      cells.append(.init(localDayKey: localDateKey(journalMillis(date), timeZone: timeZone), dayOfMonth: number))
    }
  }
  while cells.count % 7 != 0 { cells.append(nil) }
  return cells
}
struct JournalReadingDaysPanel: View {
  let state: JournalScreenState
  var body: some View {
    let data = state.calendarData
    let summary = state.summary
    AppJournalPanel(.days) { colors in
      JournalHeading(title: summary.readingDays == 1 ? "day read" : "days read", value: String(summary.readingDays),
                     line: summary.daysLine(state.period, timeZone: state.time.timeZone)) {
        if data.daysByKey.values.contains(where: { $0.finishedCount > 0 }) {
          HStack(spacing: AppLayout.smallGap) {
            AppIcon(.Star, size: AppLayout.sheetLabelTop)
              .foregroundStyle(colors.highContrast ? colors.highlight : LoopLight.Panel.finishedDay)
            Text("Finished").journalText(AppJournalTypography.caption)
          }
        }
      }
      Group {
        if state.period == .MONTH {
          month(data, colors: colors)
        } else {
          LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: AppLayout.gridGap),
                                   count: journalYearMonthColumns(compact: true)), spacing: AppLayout.gridGap) {
            ForEach(Array(data.months.enumerated()), id: \.offset) { index, cells in
              let days = cells.map { cell in cell.flatMap { data.activity($0.localDayKey) } }
              let count = days.compactMap { $0 }.count
              let label = "\(longMonthName(index)), \(counted(count, "day")) read"
              let dots = monthOfDots(index, count, cells, days, data.maxValue, colors)
              if count > 0 {
                AppCoverButton(label, action: { state.openChartMonth(index) }) { dots }
              } else {
                dots.accessibilityElement(children: .ignore).accessibilityLabel(label)
              }
            }
          }
        }
      }.padding(.top, AppLayout.gridGap)
    }
  }

  private func month(_ data: JournalCalendarData, colors: LoopColors) -> some View {
    let cells = data.months.first ?? []
    let today = localDateKey(state.time.now, timeZone: state.time.timeZone)
    return VStack(spacing: AppJournalCalendarDefaults.monthGap) {
      HStack(spacing: AppJournalCalendarDefaults.monthGap) {
        ForEach(Array(["M", "T", "W", "T", "F", "S", "S"].enumerated()), id: \.offset) { _, label in
          Text(label).journalText(AppJournalTypography.caption).frame(maxWidth: .infinity)
        }
      }.foregroundStyle(colors.muted).accessibilityHidden(true)
      AppJournalCalendarGrid(count: cells.count) { index in
        if cells.indices.contains(index), let cell = cells[index] {
          let day = data.activity(cell.localDayKey)
          AppJournalCalendarCell(number: cell.dayOfMonth, share: day.map { Double($0.heatValue) / Double(max(1, data.maxValue)) },
            today: cell.localDayKey == today, future: cell.localDayKey > today,
            finished: (day?.finishedCount ?? 0) > 0, label: day.map { journalCellDescription($0, timeZone: state.time.timeZone) },
            action: day.map { day in { state.openDay(day) } })
        } else { Rectangle().hidden() }
      }
    }
  }

  private func monthOfDots(_ index: Int, _ count: Int, _ cells: [JournalCalendarCell?],
                           _ days: [JournalActivityDay?], _ peak: Int, _ colors: LoopColors) -> some View {
    let dots = zip(cells, days).map { cell, day -> Color? in
      guard cell != nil else { return nil }
      guard let day else { return colors.onBackground.opacity(0.07) }
      if day.finishedCount > 0 { return colors.highContrast ? colors.highlight : LoopLight.Panel.finishedDay }
      let share = Double(day.heatValue) / Double(max(peak, 1))
      return colors.highContrast ? colors.positive.opacity(max(0.5, share)) : LoopLight.Panel.dot(share)
    }
    return VStack(spacing: AppLayout.smallGap) {
      HStack(spacing: AppLayout.smallGap) {
        Text(shortMonthName(index)).journalText(AppJournalTypography.tile)
        Spacer(minLength: .zero)
        if count > 0 { Text("\(count)d").journalText(AppMaterialTypography.labelMedium).foregroundStyle(colors.muted) }
      }.lineLimit(1).minimumScaleFactor(0.25)
      Canvas { context, size in
        let pitch = size.width / 7
        for (i, dot) in dots.enumerated() {
          guard let dot else { continue }
          let rect = CGRect(x: (CGFloat(i % 7) + 0.1) * pitch, y: (CGFloat(i / 7) + 0.1) * pitch,
                            width: 0.8 * pitch, height: 0.8 * pitch)
          context.fill(Path(ellipseIn: rect), with: .color(dot))
        }
      }.aspectRatio(7/6, contentMode: .fit)
    }
  }
}

func journalCellDescription(_ day: JournalActivityDay, timeZone: TimeZone = .current) -> String {
  [day.longLabel(timeZone: timeZone), day.readingMillis > 0 ? formatJournalMinutes(day.readingMillis) : nil,
   day.finishedCount > 0 ? "\(day.finishedCount) finished" : nil].compactMap { $0 }.joined(separator: ", ")
}
