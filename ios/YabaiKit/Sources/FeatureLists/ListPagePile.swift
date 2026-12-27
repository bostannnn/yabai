import CoreModel
import FeatureLibrary
import Foundation
import YabaiUI

struct ListPileFacts: Sendable {
  var items: [ReadableItem] = []
  var progress: ModelStringMap<ItemProgressSummary> = [:]
  var pages: ModelStringMap<Int> = [:]
  var timeLeft: @Sendable (ReadableItem, ItemProgressSummary) -> Int64? = { _, _ in nil }

  /// A list may skip or mix issues. Only the catalogue establishes their sequence.
  fileprivate func series(for picked: [ReadableItem]) -> ModelStringMap<LibraryPileSeries> {
    let keys = ModelStringSet(picked.compactMap { $0.seriesGroupKey() })
    guard !keys.isEmpty else { return [:] }
    let ids = ModelStringSet(picked.map(\.id))
    var groups: [[UInt16]: [ReadableItem]] = [:]
    for item in items {
      if let key = item.seriesGroupKey(), keys.contains(key) {
        groups[textKey(key), default: []].append(item)
      }
    }
    var result = ModelStringMap<LibraryPileSeries>()
    for key in keys {
      guard let members = groups[textKey(key)], members.count > 1 else { continue }
      let issues = members.sortedInCanonicalSeriesIssueOrder()
      let read: [Float] = issues.map { item in
        guard let saved = progress[item.id] else { return 0 }
        return saved.isFinished ? 1 : clamped(saved.fraction, 0, 1)
      }
      for (index, issue) in issues.enumerated() where ids.contains(issue.id) {
        result[issue.id] = LibraryPileSeries(read: read, index: index)
      }
    }
    return result
  }
}

/// The page owns the visible name; the pile only says it aloud. The next book lies in front again when the list changes.
func listPagePile(name: String, books: [UserListBook], library: ListPileFacts = .init()) -> LibraryPile {
  let start = books.nextToReadIndex ?? books.startIndex
  var seen = ModelStringSet()
  var picked: [(ReadableItem, ItemProgressSummary?)] = []
  rotation: for slice in [books[start...], books[..<start]] {
    for book in slice {
      guard let item = book.item, seen.insert(item.id) else { continue }
      picked.append((item, book.progress))
      if picked.count == libraryPileMost { break rotation }
    }
  }
  let series = library.series(for: picked.map { $0.0 })
  return LibraryPile(books: picked.map { item, saved in
    let pages = library.pages[item.id] ?? saved?.pageCount ?? item.pageCount
    let entry = LibraryPileEntry(item: item, progress: saved, lastReadAtEpochMillis: saved?.lastReadAtEpochMillis ?? 0,
                                 series: series[item.id])
    var progress = saved
    if progress?.pageCount == nil { progress?.pageCount = pages }
    let left = saved.flatMap { $0.isFinished ? nil : library.timeLeft(item, $0) }
    return LibraryPileBook(entry: entry, progress: progress, pageCount: pages, timeLeftMillis: left, fullByline: true)
  }, keepFront: false, description: name)
}

let listLargeText: Float = 1.3

func listPaneWidth(size: CGSize, scale: Float, empty: Bool) -> CGFloat? {
  guard !empty, !libraryListSlidesUp(size: size, fontScale: scale) else { return nil }
  return LoopReadingLayout.paneWidth(size, largeType: scale >= listLargeText)
}

func paneTargets(folder: [String], visible: [String], front: String, turned: Bool, strip: Bool)
  -> [ListsPair<Int, String>]
{
  guard !folder.isEmpty else { return [] }
  if turned || strip {
    let slot = folder.firstIndex { textEquals($0, front) }
    guard turned || slot != nil else { return [] }
    return [.init(slot ?? 0, front)]
  }
  let available = ModelStringSet(visible)
  var seen = ModelStringSet()
  return folder.enumerated().compactMap { index, id in
    guard available.contains(id), seen.insert(id) else { return nil }
    return ListsPair(index, id)
  }
}

/// The journal's pace calculation reads only sessions. Keep the task key independent of the app route.
public struct ListPileLibrary: Equatable, Sendable {
  let items: [ReadableItem]
  let progress: ModelStringMap<ItemProgressSummary>
  let pages: ModelStringMap<Int>
  let sessions: [JournalReadingSession]

  public init(items: [ReadableItem] = [], progress: ModelStringMap<ItemProgressSummary> = [:],
              pages: ModelStringMap<Int> = [:], sessions: [JournalReadingSession] = []) {
    self.items = items
    self.progress = progress
    self.pages = pages
    self.sessions = sessions
  }
}

struct ListPileRequest: Equatable, Sendable {
  let name: [UInt16]
  let books: [UserListBook]
  let library: ListPileLibrary

  @concurrent func build() async -> LibraryPile {
    let journal = JournalSnapshot(sessions: library.sessions)
    let facts = ListPileFacts(items: library.items, progress: library.progress, pages: library.pages) { item, saved in
      try? journal.readingTimeLeftMillis(item.id, fraction: saved.fraction)
    }
    return listPagePile(name: String(decoding: name, as: UTF16.self), books: books, library: facts)
  }
}
