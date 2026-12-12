import CoreModel
import Observation

@MainActor @Observable public final class VisibleLibraryCoverRegistry {
  @ObservationIgnored private var entries: [VisibleLibraryCoverKey: VisibleLibraryCoverEntry] = [:]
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
    entryFor(itemId, variant, coverIdentity).promoteResolvedUri(uri)
  }
  public func promoteResolvedUriWhenViewportIdle(
    itemId: String, variant: LibraryCoverVariant, uri: String, coverIdentity: String? = nil
  ) {
    let entry = entryFor(itemId, variant, coverIdentity)
    if viewportScrolling && entry.presentedUri.map(textKey) != textKey(uri) {
      entry.pendingResolvedUri = uri
      return
    }
    entry.promoteResolvedUri(uri)
  }
  public func onViewportScrollingChanged(isScrolling: Bool) {
    if viewportScrolling == isScrolling { return }
    viewportScrolling = isScrolling
    if isScrolling { return }
    // Insertion order matches Kotlin's mutableMapOf.
    for key in entryOrder {
      if let entry = entries[key], let uri = entry.pendingResolvedUri {
        entry.promoteResolvedUri(uri)
      }
    }
  }
  public func remove(itemId: String) {
    let id = textKey(itemId)
    removeAll { $0 == id }
  }
  package func removeAll(where matchesItemId: ([UInt16]) -> Bool) {
    entryOrder.removeAll { key in
      guard matchesItemId(key.itemId) else { return false }
      entries.removeValue(forKey: key)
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
    let entry = VisibleLibraryCoverEntry()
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
  var resolvedUri: String?
  @ObservationIgnored var displayedUri: String?
  @ObservationIgnored var pendingResolvedUri: String?
  var presentedUri: String? { resolvedUri ?? displayedUri }
  func promoteResolvedUri(_ uri: String) {
    if resolvedUri.map(textKey) != textKey(uri) { resolvedUri = uri }
    displayedUri = uri
    pendingResolvedUri = nil
  }
}
