import CoreModel
import Testing

@testable import FeatureLibrary

struct LibraryWindowBadgesResolveTest {
  @Test("a badge the recompute drops leaves the window badges too") func dropsBadge() async throws {
    let finished = ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true)
    let items = [book("kavita:item:1"), book("kavita:item:2")]
    var storedFinishedIds: ModelStringSet = ["kavita:item:1"]
    var recomputedProgress: ModelStringMap<ItemProgressSummary> = ["kavita:item:1": finished]
    var windowBadges = LibraryWindowBadges()
    func resolve() async {
      await resolveLibraryWindowBadges(
        renderedItems: items,
        resolver: { window in
          LibraryWindowBadges(
            displayProgressByItemId: ModelStringMap(
              window.filter { storedFinishedIds.contains($0.id) }.map { ($0.id, finished) }))
        }, emit: { windowBadges = $0 })
    }
    await resolve()
    #expect(ModelStringSet(windowBadges.displayProgressByItemId.keys) == ["kavita:item:1"])
    storedFinishedIds = []
    recomputedProgress = [:]
    await resolve()
    #expect(windowBadges.displayProgressByItemId.overlaidBy(recomputedProgress).keys.isEmpty)
  }
  private func book(_ id: String) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: .KAVITA, libraryId: "kavita:library:1", remoteId: id, title: id,
      format: .EPUB)
  }
}
