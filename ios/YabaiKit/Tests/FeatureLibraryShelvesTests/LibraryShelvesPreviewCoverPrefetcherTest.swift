import CoreModel
import FeatureLibrary
import Testing

@testable import FeatureLibraryShelves

struct LibraryShelvesPreviewCoverPrefetcherTest {
  private func remote(_ id: String, coverUrl: String? = nil) -> ReadableItem {
    ReadableItem(
      id: "kavita:\(id)", sourceType: .KAVITA, libraryId: "kavita:library", remoteId: id, title: id,
      format: .CBZ, coverUrl: coverUrl ?? "https://example.com/\(id).jpg")
  }
  @Test("preview prefetch items are capped per section and deduped") func capped() throws {
    let repeated = remote("repeat")
    let reading = [repeated] + (2...5).map { remote("continue-\($0)") }
    let next = [remote("next-1"), repeated] + (3...5).map { remote("next-\($0)") }
    let finished = (1...5).map { remote("finished-\($0)") }
    let targets = try shelfPreviewCoverPrefetchTargets(
      sections: [reading, next, finished], itemLimitPerSection: 4, variant: .Grid
    ) { item, variant in "\(variant):\(item.coverUrl ?? "")" }
    #expect(
      targets.map(\.item.remoteId) == [
        "repeat", "continue-2", "continue-3", "continue-4", "next-1", "next-3", "next-4",
        "finished-1", "finished-2", "finished-3", "finished-4",
      ])
  }
  @Test("preview prefetch keys use the requested cover variant") func variant() throws {
    let targets = try shelfPreviewCoverPrefetchTargets(
      sections: [[remote("variant")]], itemLimitPerSection: 8, variant: .GridLarge
    ) { item, variant in "\(variant):\(item.id)" }
    #expect(targets.map(\.prefetchKey) == ["GridLarge:kavita:variant"])
  }
  @Test("preview prefetch items skip local but keep remote items before cached url exists")
  func localAndUncached() throws {
    let local = ReadableItem(
      id: "local-item", sourceType: .LOCAL, libraryId: "local-library", title: "Local",
      format: .CBZ, coverUrl: "https://example.com/local.jpg")
    let targets = try shelfPreviewCoverPrefetchTargets(
      sections: [[local, remote("blank", coverUrl: "")]], itemLimitPerSection: 4, variant: .Grid
    ) { item, variant in "remote-cover:\(item.id):\(variant)" }
    #expect(targets.map(\.item.remoteId) == ["blank"])
  }
  @Test("preview prefetch items skip remote items without prefetch key") func noKey() throws {
    let targets = try shelfPreviewCoverPrefetchTargets(
      sections: [[remote("missing-key")]], itemLimitPerSection: 4, variant: .Grid
    ) { _, _ in nil }
    #expect(targets.isEmpty)
  }
}
