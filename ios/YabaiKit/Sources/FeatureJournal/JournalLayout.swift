import CoreModel

public enum JournalSlot: CaseIterable, Hashable, Sendable {
  case Summary, ReadingDays, WhenYouRead, Pages, TimeByMonth, WhatYouRead, Finished, NeedsRating,
    Lists, Ratings, MostRead
}
public struct JournalCellLayout: Hashable, Sendable {
  public var span: Int
  public var slots: [JournalSlot]
  public init(_ span: Int, _ slots: [JournalSlot]) {
    self.span = span
    self.slots = slots
  }
}
public struct JournalGroupLayout: Hashable, Sendable {
  public var label: String
  public var rows: [[JournalCellLayout]]
  public init(label: String, rows: [[JournalCellLayout]]) {
    self.label = label
    self.rows = rows
  }
}
public func journalLayout(month: Bool, wide: Bool, present: Set<JournalSlot>)
  -> [JournalGroupLayout]
{
  typealias C = JournalCellLayout
  let plan: [JournalGroupLayout] = [
    .init(
      label: "Time",
      rows: [
        [C(12, [.WhenYouRead])],
        month
          ? [C(7, [.ReadingDays]), C(5, [.Pages])]
          : [C(8, [.ReadingDays]), C(4, [.TimeByMonth, .Pages])],
        [C(12, [.Summary])],
      ]),
    .init(
      label: "Books",
      rows: [
        month
          ? [C(7, [.WhatYouRead]), C(5, [.Finished, .NeedsRating])]
          : [C(8, [.Finished]), C(4, [.NeedsRating])], [C(12, [.Lists])],
      ]),
    .init(label: "Taste", rows: [[C(4, [.Ratings]), C(8, [.MostRead])]]),
  ]
  return plan.compactMap { group in
    let rows: [[C]] = group.rows.flatMap { row -> [[C]] in
      var cells = row.map { C($0.span, $0.slots.filter { present.contains($0) }) }.filter {
        !$0.slots.isEmpty
      }
      guard !cells.isEmpty else { return [] }
      if !wide { return cells.flatMap { $0.slots.map { [C(12, [$0])] } } }
      let missing = 12 - cells.reduce(0) { $0 + $1.span }
      if let last = cells.indices.last { cells[last].span += missing }
      return [cells]
    }
    return rows.isEmpty ? nil : JournalGroupLayout(label: group.label, rows: rows)
  }
}

extension JournalGroupLayout {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.label) == textKey(rhs.label) && lhs.rows == rhs.rows
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.label))
    hasher.combine(self.rows)
  }
}
