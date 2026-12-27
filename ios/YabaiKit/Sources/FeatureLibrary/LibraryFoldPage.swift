import CoreModel
import Foundation
import Observation
import YabaiUI

@MainActor @Observable public final class LibraryFoldPage {
  private let leadingRoom: CGFloat
  public let fold: LibraryFoldState
  public let pile: AppCoverPileState
  public private(set) var metrics: LibraryFoldMetrics
  public private(set) var books: [LibraryPileBook] = []
  public private(set) var words: [LibraryPileWords] = []
  public private(set) var description = "In progress"
  public private(set) var isLoading = false
  @ObservationIgnored public var read: (ReadableItem) -> Void
  @ObservationIgnored public var details: (ReadableItem) -> Void
  @ObservationIgnored private var pending: LibraryPile?
  @ObservationIgnored private var window: Window?

  private struct Window: Equatable {
    let size: CGSize
    let statusBar: CGFloat
    let fontScale: Float
    let content: LibraryFoldContent
  }

  public init(
    leadingRoom: CGFloat = 0,
    read: @escaping (ReadableItem) -> Void = { _ in },
    details: @escaping (ReadableItem) -> Void = { _ in }
  ) {
    self.leadingRoom = leadingRoom
    self.read = read
    self.details = details
    var initial = libraryFoldMetrics(width: 0, height: 0, statusBar: 0, fontScale: 1, content: .line)
    initial.leadingRoom = leadingRoom
    metrics = initial
    fold = LibraryFoldState(range: initial.range)
    pile = AppCoverPileState(count: 0)
  }

  public var front: LibraryPileBook? {
    books.indices.contains(pile.settled) ? books[pile.settled] : nil
  }

  public func readFront() {
    guard let front else { return }
    if let order = front.order { order.onRead() } else { read(front.item) }
  }

  public func showDetails() {
    if let front { details(front.item) }
  }

  public func near() -> [Int] {
    let count = books.count
    guard count > 2 else { return Array(books.indices) }
    let middle = pile.front
    return [(middle + count - 1) % count, middle, (middle + 1) % count]
  }

  /// Keep the caller's order. A list has no series grouping or shelf selection.
  package func update(items: [ReadableItem], progressByItemId: ModelStringMap<ItemProgressSummary>) {
    let entries = items.prefix(libraryPileMost).map { item in
      let progress = progressByItemId[item.id]
      return LibraryPileEntry(item: item, progress: progress,
                              lastReadAtEpochMillis: progress?.lastReadAtEpochMillis ?? 0)
    }
    update(libraryPileOf(entries: entries, order: nil))
  }

  public func update(_ next: LibraryPile) {
    if pile.isMoving {
      let observing = pending != nil
      pending = next
      if !observing { waitForRest() }
      return
    }
    pending = nil
    let incoming = next.books
    if !textEquals(description, next.description) { description = next.description }
    let finished = !next.keepFront && front?.progress?.isComplete != true
      && incoming.indices.contains(pile.settled) && incoming[pile.settled].progress?.isComplete == true
    if finished || !books.elementsEqual(incoming, by: { textEquals($0.item.id, $1.item.id) }) {
      let keep = next.keepFront && pile.settled > 0 ? front?.item.id : nil
      let index = keep.flatMap { id in incoming.firstIndex { textEquals($0.item.id, id) } }
      pile.restock(books: incoming.count, front: index ?? 0)
    }
    books = incoming
    let labels = incoming.map(libraryPileWords)
    if labels != words { words = labels }
    let loading = incoming.isEmpty && next.isLoading
    if loading != isLoading { isLoading = loading }
    if let window, window.content != content {
      measure(size: window.size, statusBar: window.statusBar, fontScale: window.fontScale)
    }
  }

  private func waitForRest() {
    // Observation fires before the write. Recheck on the main actor after it lands,
    // also covering a second swipe that began before this callback ran.
    withObservationTracking {
      _ = pile.isMoving
    } onChange: { [weak self] in
      Task { @MainActor in
        guard let self, let next = self.pending else { return }
        self.pending = nil
        self.update(next)
      }
    }
  }

  public func bookIsClosed() {
    pile.show(0)
    if let pending { update(pending) }
  }

  private var content: LibraryFoldContent { books.isEmpty && !isLoading ? .line : .books }

  /// The page size starts below the status bar. Selection can shorten the page
  /// without changing the open header's height at this width.
  public func measure(size: CGSize, statusBar: CGFloat, fontScale: Float) {
    var room = size
    if fold.held, let window, window.size.width == size.width { room.height = window.size.height }
    let next = Window(size: room, statusBar: statusBar, fontScale: fontScale, content: content)
    guard window != next else { return }
    window = next
    var measured = libraryFoldMetrics(
      width: room.width, height: room.height + statusBar, statusBar: statusBar,
      fontScale: fontScale, content: next.content)
    measured.leadingRoom = leadingRoom
    if measured != metrics { metrics = measured }
    fold.range = measured.range
  }
}
