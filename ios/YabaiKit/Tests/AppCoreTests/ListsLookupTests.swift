import AppCore
import CoreModel
import FeatureLists
import Observation
import Synchronization
import Testing

@MainActor struct ListsLookupTests {
  @Test func routePublishesOnlyReplacementsAndKeepsCurrentBookDetails() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let route = ListsRoute(model: h.model, app: h, scope: h.scope, toast: h.toast,
                           onListItemSelected: { _, _ in })
    let original = try route.update {}
    let id = listIssue(1).id
    let changed = Mutex(false)
    withObservationTracking {
      _ = h.model.catalog[id]
    } onChange: {
      changed.withLock { $0 = true }
    }
    let unchanged = try route.update {}
    #expect(unchanged.data.lookup === original.data.lookup)
    #expect(!changed.withLock { $0 })
    h.uiState.items[0].comicMetadata?.series = "New series"
    try await h.model.refreshCatalog(h.model.catalogInputs(h.uiState))
    let replacement = try route.update {}
    #expect(replacement.data.lookup !== original.data.lookup)
    #expect(changed.withLock { $0 })
    #expect(h.model.catalog[id]?.comicMetadata?.series == "New series")
    #expect(original.data.itemsById[id]?.comicMetadata?.series == "Akira")
  }
}
