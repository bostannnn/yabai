import CoreGraphics
import DataRepository
import Foundation
import Synchronization

/// One per app graph. A small fixed set of lanes bounds simultaneous ImageIO work.
/// Waiters recheck the cache after acquiring a lane, so cancellation of one view
/// cannot cancel another view's request or leave an orphaned task.
package final class DecodedCoverCache: Sendable {
  private struct Key: Hashable {
    let file: URL
    let width: Int
    let height: Int
  }
  private struct Entry {
    let image: CGImage
    let revision: CoverFileRevision
    let cost: Int
    var access: UInt64
  }
  private struct State {
    var entries: [Key: Entry] = [:]
    var generation: UInt64 = 0
    var cost = 0
    var clock: UInt64 = 0
  }
  private let state = Mutex(State())
  private let lanes = (0..<4).map { _ in AsyncMutex() }
  private let budget: Int

  package init(budget: Int = 40 * 1024 * 1024) { self.budget = budget }

  // Presentation hint for versioned remote files only. The regular load still
  // checks the file revision off-main, even when the first frame uses this hit.
  package func hint(file: URL, width: Int, height: Int) -> CGImage? {
    state.withLock { $0.entries[Key(file: file, width: width, height: height)]?.image }
  }

  func clear() {
    state.withLock {
      $0.generation &+= 1
      $0.entries.removeAll()
      $0.cost = 0
    }
  }

  @concurrent package func image(
    file: URL, width: Int, height: Int, resolver: RemoteCoverCacheResolver?,
    decode: @Sendable () async throws -> CGImage?
  ) async throws -> CGImage? {
    let key = Key(file: file, width: width, height: height)
    let lane = lanes[Int(UInt(bitPattern: key.hashValue) % UInt(lanes.count))]
    try await lane.lock()
    defer { lane.unlock() }
    try Task.checkCancellation()
    let initial = CoverFileRevision(file)
    let (generation, hit) = state.withLock { state -> (UInt64, CGImage?) in
      guard let old = state.entries[key] else { return (state.generation, nil) }
      guard old.revision == initial else {
        state.entries[key] = nil
        state.cost -= old.cost
        return (state.generation, nil)
      }
      state.clock &+= 1
      state.entries[key]?.access = state.clock
      return (state.generation, old.image)
    }
    guard var revision = initial else { return nil }
    if let hit { return hit }

    var decoded = try await decode()
    try Task.checkCancellation()
    if decoded == nil, let resolver, try await resolver.repairThumbnail(file, failed: revision) {
      guard let current = CoverFileRevision(file) else { return nil }
      revision = current
      decoded = try await decode()
    }
    try Task.checkCancellation()
    guard let image = decoded, CoverFileRevision(file) == revision else { return nil }
    let (cost, overflow) = image.bytesPerRow.multipliedReportingOverflow(by: image.height)
    guard !overflow, cost > 0, cost <= budget else { return image }
    state.withLock { state in
      guard state.generation == generation else { return }
      if let old = state.entries.removeValue(forKey: key) { state.cost -= old.cost }
      while state.cost > budget - cost || state.entries.count >= 96 {
        guard let oldest = state.entries.min(by: { $0.value.access < $1.value.access }) else { break }
        state.entries[oldest.key] = nil
        state.cost -= oldest.value.cost
      }
      state.clock &+= 1
      state.entries[key] = Entry(image: image, revision: revision, cost: cost, access: state.clock)
      state.cost += cost
    }
    return image
  }
}
