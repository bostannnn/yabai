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
  init(_ overview: JournalPeriodOverview) {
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
    JournalPanel("Reading days", summary: "Tap a day for what you read") {
      if state.period == .MONTH { month(state.selected, numbers: true, data: data) }
      else {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: AppJournalCalendarDefaults.monthSpacing), count: journalYearMonthColumns(compact: true)), spacing: AppJournalCalendarDefaults.yearRowSpacing) {
          ForEach(0..<12, id: \.self) { index in
            if let date = calendarIn(state.time.timeZone).date(byAdding: .month, value: index, to: journalDate(state.selected)) {
              VStack(alignment: .leading, spacing: AppLayout.countGap) { Text(longMonthName(index)).appTextStyle(AppJournalTypography.caption); month(journalMillis(date), numbers: false, data: data) }
            }
          }
        }
      }
      AppJournalHeatLegend(showFinished: state.period == .MONTH)
    }
  }
  private func month(_ start: Int64, numbers: Bool, data: JournalCalendarData) -> some View {
    let cells = journalMonthCells(start, timeZone: state.time.timeZone)
    return VStack(spacing: numbers ? AppJournalCalendarDefaults.monthGap : AppJournalCalendarDefaults.yearGap) {
      if numbers {
        HStack(spacing: AppJournalCalendarDefaults.monthGap) {
          ForEach(Array(["M", "T", "W", "T", "F", "S", "S"].enumerated()), id: \.offset) { _, label in
            Text(label).appTextStyle(AppJournalTypography.caption).frame(maxWidth: .infinity)
          }
        }
      }
      AppJournalCalendarGrid(count: cells.count, numbers: numbers) { index in
        if cells.indices.contains(index), let cell = cells[index] {
          let day = data.activity(cell.localDayKey)
          AppJournalCalendarCell(number: numbers ? cell.dayOfMonth : nil, level: day.map { journalHeatLevel($0.heatValue, data.maxValue) } ?? 0,
            today: cell.localDayKey == localDateKey(state.time.now, timeZone: state.time.timeZone), future: cell.localDayKey > localDateKey(state.time.now, timeZone: state.time.timeZone),
            finished: numbers && (day?.finishedCount ?? 0) > 0, label: day.map(journalCellDescription), action: day.map { day in { state.openDay(day) } })
        } else { Rectangle().hidden() }
      }
    }
  }
}
func journalCellDescription(_ day: JournalActivityDay) -> String {
  [day.longLabel(), day.readingMillis > 0 ? formatJournalMinutes(day.readingMillis) : nil,
   day.finishedCount > 0 ? "\(day.finishedCount) finished" : nil].compactMap { $0 }.joined(separator: ", ")
}
