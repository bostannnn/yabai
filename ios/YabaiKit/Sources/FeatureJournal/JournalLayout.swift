import CoreModel

public enum JournalSlot: CaseIterable, Hashable, Sendable {
  case WhenYouRead, ReadingDays, Ratings, Pages, TimeByMonth, WhatYouRead, Finished, MostRead, Lists
}
public struct JournalCellLayout: Hashable, Sendable {
  public var span: Int
  public var slots: [JournalSlot]
  public init(_ span: Int, _ slots: [JournalSlot]) {
    self.span = span
    self.slots = slots
  }
}
public func journalLayout(month: Bool, wide: Bool, present: Set<JournalSlot>) -> [[JournalCellLayout]] {
  typealias C = JournalCellLayout
  let plan = [
    [C(12, [.WhenYouRead])],
    [C(7, [.ReadingDays]), C(5, [.Ratings, .Pages])],
    [C(7, [.WhatYouRead]), C(5, [.Finished])],
    month ? [C(12, [.MostRead])] : [C(5, [.TimeByMonth]), C(7, [.MostRead])],
    [C(12, [.Lists])],
  ]
  return plan.flatMap { row -> [[C]] in
    var cells = row.map { C($0.span, $0.slots.filter(present.contains)) }.filter { !$0.slots.isEmpty }
    guard let last = cells.indices.last else { return [] }
    if !wide { return cells.flatMap { $0.slots.map { [C(12, [$0])] } } }
    let missing = 12 - cells.reduce(0) { $0 + $1.span }
    cells[last].span += missing
    return [cells]
  }
}
