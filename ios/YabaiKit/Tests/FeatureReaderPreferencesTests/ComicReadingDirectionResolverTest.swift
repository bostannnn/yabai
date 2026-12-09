import CoreModel
import Testing

@testable import FeatureReaderPreferences

struct ComicReadingDirectionResolverTest {
  private let seriesKey = "kavita:library:comics::Akira"
  private var item: ReadableItem {
    ReadableItem(
      id: "kavita:item:akira-1", sourceType: .KAVITA, libraryId: "kavita:library:comics",
      remoteId: "akira-1", remoteFileType: "Akira", title: "Akira 001", format: .CBZ)
  }
  @Test("resolve comic reading direction prefers item override over series and library")
  func itemOverride() {
    let preferences = ComicReadingDirectionPreferences(
      libraryDirectionsById: [item.libraryId: .ltr], seriesDirectionsByKey: [seriesKey: .rtl])
    #expect(
      resolveComicReadingDirection(item: item, itemOverride: .ltr, preferences: preferences) == .ltr
    )
  }
  @Test("resolve comic reading direction falls back to library when series override missing")
  func libraryFallback() {
    let preferences = ComicReadingDirectionPreferences(libraryDirectionsById: [item.libraryId: .rtl]
    )
    #expect(
      resolveComicReadingDirection(item: item, itemOverride: nil, preferences: preferences) == .rtl)
  }
  @Test("normalize series override clears override when it matches library")
  func normalizeSeries() {
    let preferences = ComicReadingDirectionPreferences(libraryDirectionsById: [item.libraryId: .rtl]
    )
    #expect(
      normalizeComicSeriesDirectionOverride(
        item: item, selectedDirection: .rtl, preferences: preferences) == nil)
  }
  @Test("normalize item override clears override when it matches inherited series direction")
  func normalizeItem() {
    let preferences = ComicReadingDirectionPreferences(
      libraryDirectionsById: [item.libraryId: .ltr], seriesDirectionsByKey: [seriesKey: .rtl])
    #expect(
      normalizeComicItemDirectionOverride(
        item: item, selectedDirection: .rtl, preferences: preferences) == nil)
  }
  @Test("normalize item override persists when it differs from inherited direction")
  func retainItem() {
    let preferences = ComicReadingDirectionPreferences(libraryDirectionsById: [item.libraryId: .rtl]
    )
    #expect(
      normalizeComicItemDirectionOverride(
        item: item, selectedDirection: .ltr, preferences: preferences) == .ltr)
  }
}
