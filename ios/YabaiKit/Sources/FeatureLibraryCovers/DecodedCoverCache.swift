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

  package init(budget: Int = DecodedCoverCache.deviceBudget) { self.budget = budget }

  /// A share of the device's memory, as Coil takes on Android: a page of the Library and the piles of Lists have to
  /// fit together, or each of them loads again on every visit. One cover of the pile takes about 3 MB.
  package static let deviceBudget = budget(physicalMemory: ProcessInfo.processInfo.physicalMemory)
  static func budget(physicalMemory: UInt64) -> Int {
    let megabyte = 1024 * 1024
    return min(384 * megabyte, max(64 * megabyte, Int(clamping: physicalMemory / 24)))
  }

  // Presentation hint for versioned remote files only. The regular load still
  // checks the file revision off-main, even when the first frame uses this hit.
  package func hint(file: URL, width: Int, height: Int) -> CGImage? {
    state.withLock { $0.entries[Key(file: file, width: width, height: height)]?.image }
  }

  /// Gives memory back and keeps the covers that were on screen last.
  package func trim(toFraction fraction: Double) {
    let target = Int(Double(budget) * min(1, max(0, fraction)))
    state.withLock {
      // A decode that is still running must not fill the room again.
      $0.generation &+= 1
      Self.evict(&$0, downTo: target)
    }
  }

  private static func evict(_ state: inout State, downTo target: Int) {
    guard state.cost > target else { return }
    for (key, entry) in state.entries.sorted(by: { $0.value.access < $1.value.access }) {
      state.entries[key] = nil
      state.cost -= entry.cost
      if state.cost <= target { return }
    }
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
      Self.evict(&state, downTo: budget - cost)
      state.clock &+= 1
      state.entries[key] = Entry(image: image, revision: revision, cost: cost, access: state.clock)
      state.cost += cost
    }
    return image
  }
}
