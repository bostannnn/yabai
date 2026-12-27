import CoreModel
import Foundation
import Observation

public typealias LibrarySeriesStackResolver =
  @Sendable ([ReadableItem]) async throws -> ModelStringMap<LibrarySeriesStack>

extension ReadableItem {
  public var isComicSeries: Bool {
    isComic && format != .EPUB && (issueCount ?? 0) > 0 && isSeriesContainer()
  }
}

/// Access only real slots in the window. A departing tile can be hundreds of rows away.
func librarySeriesStackTargets(
  visibleIndices: [Int], leadingCount: Int, itemCount: Int, item: (Int) -> ReadableItem?
) -> [ReadableItem] {
  guard leadingCount >= 0, itemCount > 0 else { return [] }
  let visible = visibleIndices.compactMap { slot -> Int? in
    guard slot >= leadingCount, slot - leadingCount < itemCount else { return nil }
    return slot - leadingCount
  }
  guard let last = visible.max() else { return [] }
  let end = last + 1 + min(visible.count, itemCount - last - 1)
  var seen = ModelStringSet()
  return (visible + (last + 1..<end)).compactMap { index in
    guard let root = item(index), root.isComicSeries, seen.insert(root.id) else { return nil }
    return root
  }
}

@MainActor @Observable final class LibrarySeriesStackEntry {
  fileprivate(set) var stack: LibrarySeriesStack?
}

@MainActor @Observable final class LibrarySeriesStacks {
  // A mounted tile holds its own entry. A batch eviction must not break that subscription.
  private struct WeakEntry { weak var value: LibrarySeriesStackEntry? }
  @ObservationIgnored private var mounted: [[UInt16]: WeakEntry] = [:]
  @ObservationIgnored private var retained: [[UInt16]: LibrarySeriesStackEntry] = [:]
  @ObservationIgnored private var known = ModelStringMap<ReadableItem>()
  @ObservationIgnored private var generation: Int64?
  @ObservationIgnored private var revision = 0

  var count: Int { retained.count }

  func entry(for id: String) -> LibrarySeriesStackEntry {
    let key = textKey(id)
    if let entry = mounted[key]?.value { return entry }
    if mounted.count >= 512 { mounted = mounted.filter { $0.value.value != nil } }
    let entry = LibrarySeriesStackEntry()
    mounted[key] = WeakEntry(value: entry)
    return entry
  }

  func invalidate() {
    revision += 1
    known = [:]
  }

  func update(
    targets: [ReadableItem], generation: Int64, resolve: LibrarySeriesStackResolver,
    current: () -> Bool
  ) async throws {
    if self.generation != generation {
      self.generation = generation
      invalidate()
    }
    let roots = targets.filter { known[$0.id] != $0 }
    guard !roots.isEmpty else { return }
    revision += 1
    let ticket = revision
    let result: ModelStringMap<LibrarySeriesStack>
    do { result = try await resolve(roots) }
    catch {
      try Task.checkCancellation()
      if error is CancellationError { throw error }
      return
    }
    try Task.checkCancellation()
    guard ticket == revision, current() else { return }
    for root in roots {
      guard let stack = result[root.id] else { continue }
      let slot = entry(for: root.id)
      retained[textKey(root.id)] = slot
      known[root.id] = root
      if slot.stack != stack { slot.stack = stack }
    }
    if retained.count > 256 {
      let keep = Set(targets.prefix(256).map { textKey($0.id) })
      retained = retained.filter { keep.contains($0.key) }
      known = ModelStringMap(known.compactMap { keep.contains(textKey($0.key)) ? ($0.key, $0.value) : nil })
    }
  }
}

extension LibraryScreenState {
  func observeSeriesStacks(generation: Int64) async throws {
    guard let resolve = seriesStackResolver else { return }
    let version = revision
    let window = paging?.revision
    let moving = scrolling
    let start = ContinuousClock.now
    let changes = Observations { self.prefetchChange }
    for await change in changes {
      if moving {
        try await Task.sleep(until: max(start, change) + .milliseconds(REMOTE_COVER_PREFETCH_SCROLL_DELAY_MILLIS),
                             clock: .continuous)
      }
      try Task.checkCancellation()
      guard revision == version, paging?.revision == window, moving == scrolling else { return }
      guard change == prefetchChange else { continue }
      try await resolveSeriesWindow(generation: generation, resolve: resolve)
    }
  }

  func resolveSeriesWindow(generation: Int64, resolve: LibrarySeriesStackResolver) async throws {
    let version = revision
    let window = paging?.revision
    let change = prefetchChange
    let targets = librarySeriesStackTargets(
      visibleIndices: visibleIndices, leadingCount: leadingCount, itemCount: itemCount, item: item(at:))
    try await seriesStacks.update(targets: targets, generation: generation, resolve: resolve) {
      self.revision == version && self.paging?.revision == window && self.prefetchChange == change
    }
  }
}
