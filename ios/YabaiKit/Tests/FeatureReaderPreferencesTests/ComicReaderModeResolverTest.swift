import CoreModel
import Testing

@testable import FeatureReaderPreferences

struct ComicReaderModeResolverTest {
  private let seriesKey = "kavita:library:webtoons::Tower of God"
  private var item: ReadableItem {
    ReadableItem(
      id: "kavita:item:tog-1", sourceType: .KAVITA, libraryId: "kavita:library:webtoons",
      remoteId: "tog-1", remoteFileType: "Tower of God", title: "Tower of God 001", format: .CBZ)
  }
  @Test("resolve comic reader mode prefers item override over series and library")
  func itemOverride() {
    let preferences = ComicReaderModePreferences(
      libraryModesById: [item.libraryId: .paged], seriesModesByKey: [seriesKey: .verticalScroll])
    #expect(
      resolveComicReaderMode(item: item, itemOverride: .paged, preferences: preferences) == .paged)
  }
  @Test("resolve comic reader mode falls back to library when series override missing")
  func libraryFallback() {
    let preferences = ComicReaderModePreferences(libraryModesById: [item.libraryId: .verticalScroll]
    )
    #expect(
      resolveComicReaderMode(item: item, itemOverride: nil, preferences: preferences)
        == .verticalScroll)
  }
  @Test("normalize series mode override clears override when it matches library")
  func normalizeSeries() {
    let preferences = ComicReaderModePreferences(libraryModesById: [item.libraryId: .verticalScroll]
    )
    #expect(
      normalizeComicSeriesModeOverride(
        item: item, selectedMode: .verticalScroll, preferences: preferences) == nil)
  }
  @Test("normalize item mode override clears override when it matches inherited series mode")
  func normalizeItem() {
    let preferences = ComicReaderModePreferences(
      libraryModesById: [item.libraryId: .paged], seriesModesByKey: [seriesKey: .verticalScroll])
    #expect(
      normalizeComicItemModeOverride(
        item: item, selectedMode: .verticalScroll, preferences: preferences) == nil)
  }
  @Test("normalize item mode override persists when it differs from inherited mode")
  func retainItem() {
    let preferences = ComicReaderModePreferences(libraryModesById: [item.libraryId: .verticalScroll]
    )
    #expect(
      normalizeComicItemModeOverride(item: item, selectedMode: .paged, preferences: preferences)
        == .paged)
  }
  @Test(
    "reconciliation clears redundant stored series override even when series items are not loaded")
  func unloadedSeries() {
    let preferences = ComicReaderModePreferences(
      libraryModesById: ["kavita:library:webtoons": .verticalScroll],
      seriesModesByKey: ["kavita:library:webtoons::Tower of God": .verticalScroll])
    let plan = buildComicReaderModeReconciliationPlan(
      preferences: preferences, items: [], itemOverridesByItemId: [:])
    #expect(plan.seriesOverrideUpdatesByKey == ["kavita:library:webtoons::Tower of God": nil])
    #expect(plan.itemOverrideUpdatesByItemId.isEmpty)
  }
}
