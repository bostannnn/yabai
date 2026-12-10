import Observation
import Synchronization
import Testing

@testable import FeatureLibraryCovers

@MainActor struct VisibleLibraryCoverRegistryTest {
  let registry = VisibleLibraryCoverRegistry()
  @Test(
    "resolved cover promotion is deferred while viewport is scrolling when fallback is already displayed"
  ) func deferredFallback() {
    registry.rememberDisplayedFallbackUri(
      itemId: "item-1", variant: .Grid, uri: "https://fallback.example/cover.jpg")
    registry.onViewportScrollingChanged(isScrolling: true)
    registry.promoteResolvedUriWhenViewportIdle(
      itemId: "item-1", variant: .Grid, uri: "file:///cached/cover.jpg")
    #expect(
      registry.presentedUriFor(itemId: "item-1", variant: .Grid)
        == "https://fallback.example/cover.jpg")
    registry.onViewportScrollingChanged(isScrolling: false)
    #expect(
      registry.presentedUriFor(itemId: "item-1", variant: .Grid) == "file:///cached/cover.jpg")
  }
  @Test("resolved cover promotion from empty presentation is deferred while viewport is scrolling")
  func deferredEmpty() {
    registry.onViewportScrollingChanged(isScrolling: true)
    registry.promoteResolvedUriWhenViewportIdle(
      itemId: "item-2", variant: .Grid, uri: "file:///cached/cover.jpg")
    #expect(registry.presentedUriFor(itemId: "item-2", variant: .Grid) == nil)
    registry.onViewportScrollingChanged(isScrolling: false)
    #expect(
      registry.presentedUriFor(itemId: "item-2", variant: .Grid) == "file:///cached/cover.jpg")
  }
  @Test("immediate resolved cover promotion updates presentation while viewport is scrolling")
  func immediate() {
    registry.onViewportScrollingChanged(isScrolling: true)
    registry.promoteResolvedUriImmediately(
      itemId: "item-6", variant: .Grid, uri: "file:///cached/cover.jpg")
    #expect(
      registry.presentedUriFor(itemId: "item-6", variant: .Grid) == "file:///cached/cover.jpg")
  }
  @Test("latest pending promotion wins when multiple resolved covers arrive while scrolling")
  func latest() {
    registry.rememberDisplayedFallbackUri(
      itemId: "item-5", variant: .Grid, uri: "https://fallback.example/cover.jpg")
    registry.onViewportScrollingChanged(isScrolling: true)
    registry.promoteResolvedUriWhenViewportIdle(
      itemId: "item-5", variant: .Grid, uri: "file:///cached/old-cover.jpg")
    registry.promoteResolvedUriWhenViewportIdle(
      itemId: "item-5", variant: .Grid, uri: "file:///cached/new-cover.jpg")
    #expect(
      registry.presentedUriFor(itemId: "item-5", variant: .Grid)
        == "https://fallback.example/cover.jpg")
    registry.onViewportScrollingChanged(isScrolling: false)
    #expect(
      registry.presentedUriFor(itemId: "item-5", variant: .Grid) == "file:///cached/new-cover.jpg")
  }
  @Test("new fallback does not override a resolved cover already being displayed") func fallback() {
    registry.promoteResolvedUriImmediately(
      itemId: "item-3", variant: .Detail, uri: "file:///cached/detail.jpg")
    registry.rememberDisplayedFallbackUri(
      itemId: "item-3", variant: .Detail, uri: "https://fallback.example/detail.jpg")
    #expect(
      registry.presentedUriFor(itemId: "item-3", variant: .Detail) == "file:///cached/detail.jpg")
  }
  @Test("querying a missing cover creates an entry for later promotion") func missing() {
    #expect(!registry.containsEntry(itemId: "item-4", variant: .Grid))
    #expect(registry.presentedUriFor(itemId: "item-4", variant: .Grid) == nil)
    #expect(registry.containsEntry(itemId: "item-4", variant: .Grid))
  }
  @Test("Added: presented URI observation tracks promotion but not fallback")
  func addedObservation() {
    let changed = Mutex(0)
    withObservationTracking {
      _ = registry.presentedUriFor(itemId: "observed", variant: .Grid)
    } onChange: {
      changed.withLock { $0 += 1 }
    }
    registry.rememberDisplayedFallbackUri(itemId: "observed", variant: .Grid, uri: "fallback")
    #expect(changed.withLock { $0 } == 0)
    registry.onViewportScrollingChanged(isScrolling: true)
    registry.promoteResolvedUriWhenViewportIdle(itemId: "observed", variant: .Grid, uri: "resolved")
    #expect(changed.withLock { $0 } == 0)
    registry.onViewportScrollingChanged(isScrolling: false)
    #expect(changed.withLock { $0 } == 1)
    #expect(registry.presentedUriFor(itemId: "observed", variant: .Grid) == "resolved")
  }
  @Test("Added: variant and identity isolation and removal") func addedKeys() {
    registry.promoteResolvedUriImmediately(
      itemId: "a", variant: .Grid, uri: "one", coverIdentity: "v1")
    registry.promoteResolvedUriImmediately(
      itemId: "a", variant: .Detail, uri: "two", coverIdentity: "v2")
    registry.promoteResolvedUriImmediately(itemId: "b", variant: .Grid, uri: "three")
    #expect(registry.resolvedUriFor(itemId: "a", variant: .Grid, coverIdentity: "v2") == nil)
    registry.remove(itemId: "a")
    #expect(!registry.containsEntry(itemId: "a", variant: .Grid, coverIdentity: "v1"))
    #expect(!registry.containsEntry(itemId: "a", variant: .Detail, coverIdentity: "v2"))
    #expect(registry.resolvedUriFor(itemId: "b", variant: .Grid) == "three")
  }
}
