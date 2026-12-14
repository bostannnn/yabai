import CoreModel
import Testing

@testable import FeatureReaderPreferences

struct ComicReadingDirectionNormalizationTest {
  @Test("global reconciliation clears stale series and item overrides after parent changes")
  func reconciliation() {
    let library = "kavita:library:comics"
    let item = ReadableItem(
      id: "akira-1", sourceType: .KAVITA, libraryId: library, remoteId: "akira-1",
      remoteFileType: "Akira", title: "Akira #1", format: .CBZ,
      comicMetadata: ComicMetadata(series: "Akira"))
    let preferences = ComicReadingDirectionPreferences(
      libraryDirectionsById: [library: .rtl], seriesDirectionsByKey: [library + "::Akira": .rtl])
    let plan = buildComicReadingDirectionReconciliationPlan(
      preferences: preferences, items: [item], itemOverridesByItemId: [item.id: .rtl])
    #expect(plan.seriesOverrideUpdatesByKey == [library + "::Akira": nil])
    #expect(plan.itemOverrideUpdatesByItemId == [item.id: nil])
  }
}
