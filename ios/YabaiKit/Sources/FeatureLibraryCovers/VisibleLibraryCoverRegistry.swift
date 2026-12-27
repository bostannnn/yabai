import CoreModel
import Observation

@MainActor @Observable public final class VisibleLibraryCoverRegistry {
  @ObservationIgnored private var entries: [VisibleLibraryCoverKey: VisibleLibraryCoverEntry] = [:]
  @ObservationIgnored private var nextOrder = 0
  @ObservationIgnored private var pending: [Int: VisibleLibraryCoverEntry] = [:]
  internal var pendingCount: Int { pending.count }
  @ObservationIgnored private var viewportScrolling = false
  public init() {}
  public func presentedUriFor(
    itemId: String, variant: LibraryCoverVariant, coverIdentity: String? = nil
  ) -> String? {
    let entry = entryFor(itemId, variant, coverIdentity)
    return entry.resolvedUri ?? entry.displayedUri
  }
  public func resolvedUriFor(
    itemId: String, variant: LibraryCoverVariant, coverIdentity: String? = nil
  ) -> String? {
    entryFor(itemId, variant, coverIdentity).resolvedUri
  }
  package func hasPendingUri(
    itemId: String, variant: LibraryCoverVariant, coverIdentity: String?
  ) -> Bool {
    entryFor(itemId, variant, coverIdentity).pendingResolvedUri != nil
  }
  // SwiftUI can ask for the same missing image on every body update. A lookup
  // triggered by display runs once per entry. Explicit prefetch may always retry.
  package func beginDisplayLookup(
    itemId: String, variant: LibraryCoverVariant, coverIdentity: String?
  ) -> Bool {
    let entry = entryFor(itemId, variant, coverIdentity)
    guard !entry.lookupStarted, entry.pendingResolvedUri == nil else { return false }
    entry.lookupStarted = true
    return true
  }
  package func discardMissingFile(
    itemId: String, variant: LibraryCoverVariant, coverIdentity: String?
  ) {
    let entry = entryFor(itemId, variant, coverIdentity)
    pending[entry.order] = nil
    entry.pendingResolvedUri = nil
    if entry.resolvedUri != nil {
      entry.displayedUri = nil
      entry.resolvedUri = nil
    }
  }
  public func rememberDisplayedFallbackUri(
    itemId: String, variant: LibraryCoverVariant, uri: String, coverIdentity: String? = nil
  ) {
    let entry = entryFor(itemId, variant, coverIdentity)
    if entry.resolvedUri != nil { return }
    entry.displayedUri = uri
  }
  public func promoteResolvedUriImmediately(
    itemId: String, variant: LibraryCoverVariant, uri: String, coverIdentity: String? = nil
  ) {
    let entry = entryFor(itemId, variant, coverIdentity)
    pending[entry.order] = nil
    entry.promoteResolvedUri(uri)
  }
  public func promoteResolvedUriWhenViewportIdle(
    itemId: String, variant: LibraryCoverVariant, uri: String, coverIdentity: String? = nil
  ) {
    let entry = entryFor(itemId, variant, coverIdentity)
    if viewportScrolling && entry.presentedUri.map(textKey) != textKey(uri) {
      entry.pendingResolvedUri = uri
      pending[entry.order] = entry
      return
    }
    pending[entry.order] = nil
    entry.promoteResolvedUri(uri)
  }
  public func onViewportScrollingChanged(isScrolling: Bool) {
    if viewportScrolling == isScrolling { return }
    viewportScrolling = isScrolling
    guard !isScrolling, !pending.isEmpty else { return }
    // Match Kotlin's registry insertion order, independent of completion order.
    let ready = pending.sorted { $0.key < $1.key }
    pending = [:]
    for (_, entry) in ready {
      if let uri = entry.pendingResolvedUri { entry.promoteResolvedUri(uri) }
    }
  }
  public func remove(itemId: String) {
    let id = textKey(itemId)
    removeAll { $0 == id }
  }
  /// With `keepingSaved`, a cover whose file is on the device keeps its address: a changed cover has another identity,
  /// so another entry, and the next check drops a file that is gone.
  package func removeAll(keepingSaved: Bool = false, where matchesItemId: ([UInt16]) -> Bool) {
    entryOrder.removeAll { key in
      guard matchesItemId(key.itemId) else { return false }
      if keepingSaved, let kept = entries[key], kept.resolvedUri?.hasPrefix("file:") == true {
        // One that waits for the end of a scroll was found before the sync.
        pending[kept.order] = nil
        kept.pendingResolvedUri = nil
        return false
      }
      if let removed = entries.removeValue(forKey: key) {
        pending[removed.order] = nil
        removed.pendingResolvedUri = nil
      }
      return true
    }
  }
  internal func containsEntry(
    itemId: String, variant: LibraryCoverVariant, coverIdentity: String? = nil
  ) -> Bool {
    entries[
      VisibleLibraryCoverKey(
        itemId: textKey(itemId), variant: variant, coverIdentity: coverIdentity.map(textKey))]
      != nil
  }
  @ObservationIgnored private var entryOrder: [VisibleLibraryCoverKey] = []
  private func entryFor(_ itemId: String, _ variant: LibraryCoverVariant, _ coverIdentity: String?)
    -> VisibleLibraryCoverEntry
  {
    let key = VisibleLibraryCoverKey(
      itemId: textKey(itemId), variant: variant, coverIdentity: coverIdentity.map(textKey))
    if let entry = entries[key] { return entry }
    let entry = VisibleLibraryCoverEntry(order: nextOrder)
    nextOrder &+= 1
    entries[key] = entry
    entryOrder.append(key)
    return entry
  }
}
private struct VisibleLibraryCoverKey: Hashable {
  let itemId: [UInt16]
  let variant: LibraryCoverVariant
  let coverIdentity: [UInt16]?
}
@MainActor @Observable private final class VisibleLibraryCoverEntry {
  let order: Int
  init(order: Int) { self.order = order }
  var resolvedUri: String?
  @ObservationIgnored var lookupStarted = false
  @ObservationIgnored var displayedUri: String?
  @ObservationIgnored var pendingResolvedUri: String?
  var presentedUri: String? { resolvedUri ?? displayedUri }
  func promoteResolvedUri(_ uri: String) {
    if resolvedUri.map(textKey) != textKey(uri) { resolvedUri = uri }
    displayedUri = uri
    pendingResolvedUri = nil
  }
}
