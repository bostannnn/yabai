import CoreModel

public func librarySeriesGrid(
  visible: [ReadableItem], progressByItemId: ModelStringMap<ItemProgressSummary>,
  unreadFirst: Bool, searching: Bool
) -> [ReadableItem] {
  guard unreadFirst && !searching else { return visible }
  return unreadFirstIndices(visible, progressByItemId).map { visible[$0] }
}

private func unreadFirstIndices(
  _ issues: [ReadableItem], _ progress: ModelStringMap<ItemProgressSummary>
) -> [Int] {
  let next = librarySeriesNextIssue(issues: issues, progressByItemId: progress)
  let start = next.flatMap { next in issues.firstIndex { textEquals($0.id, next.item.id) } } ?? 0
  var read = [Int](), gaps = [Int](), unread = [Int]()
  for (index, issue) in issues.enumerated() {
    if progress[issue.id]?.isComplete == true { read.append(index) }
    else if index < start { gaps.append(index) }
    else { unread.append(index) }
  }
  return unread + gaps + read.reversed()
}

public func librarySeriesPile(
  issues: [ReadableItem], progressByItemId: ModelStringMap<ItemProgressSummary>,
  isLoading: Bool = false, pageCountByItemId: ModelStringMap<Int> = [:],
  readingTimeLeftMillis: (ReadableItem, ItemProgressSummary) -> Int64? = { _, _ in nil }
) -> LibraryPile {
  let read = issues.map { item -> Float in
    let progress = progressByItemId[item.id]
    return progress?.isComplete == true ? 1 : clamped(progress?.fraction ?? 0, 0, 1)
  }
  let order: [Int]
  if !read.isEmpty && read.allSatisfy({ $0 == 1 }) {
    order = [0] + issues.indices.dropFirst().reversed()
  } else {
    order = unreadFirstIndices(issues, progressByItemId)
  }
  let total = read.reduce(0, +)
  let books = order.prefix(libraryPileMost).map { index in
    let item = issues[index]
    let progress = progressByItemId[item.id]
    let entry = LibraryPileEntry(
      item: item, progress: progress, lastReadAtEpochMillis: progress?.lastReadAtEpochMillis ?? 0,
      series: .init(read: read, index: index, total: total))
    return LibraryPileBook(
      entry: entry, pageCount: pageCountByItemId[item.id] ?? item.pageCount,
      timeLeftMillis: progress.flatMap { $0.isComplete ? nil : readingTimeLeftMillis(item, $0) })
  }
  return LibraryPile(books: books, isLoading: isLoading, keepFront: false,
                     description: librarySeriesKind(issues: issues).plural)
}
