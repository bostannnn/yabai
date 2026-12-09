import CoreCommon
import CoreModel
import Testing

@testable import FeatureReaderPreferences

struct ReaderPreferencesEdgeCasesTest {
  private let item = ReadableItem(
    id: "item", sourceType: .KAVITA, libraryId: "library",
    remoteFileType: "Series", title: "Series 1", format: .CBZ)

  @Test("resolvers use defaults and retain series choices that differ from the library")
  func defaultsAndOverrides() {
    #expect(
      resolveComicReaderMode(
        item: item, itemOverride: nil, preferences: ComicReaderModePreferences()) == .paged)
    #expect(
      resolveComicReadingDirection(
        item: item, itemOverride: nil, preferences: ComicReadingDirectionPreferences()) == .ltr)
    #expect(
      normalizeComicSeriesModeOverride(
        item: item, selectedMode: .verticalScroll, preferences: ComicReaderModePreferences())
        == .verticalScroll)
    #expect(
      normalizeComicSeriesDirectionOverride(
        item: item, selectedDirection: .rtl, preferences: ComicReadingDirectionPreferences())
        == .rtl)
    #expect(
      resolveComicReaderMode(
        item: item, itemOverride: nil,
        preferences: ComicReaderModePreferences(seriesModesByKey: [
          "library::Series": .verticalScroll
        ])) == .verticalScroll)
    #expect(
      resolveComicReadingDirection(
        item: item, itemOverride: nil,
        preferences: ComicReadingDirectionPreferences(seriesDirectionsByKey: [
          "library::Series": .rtl
        ])) == .rtl)
  }
  @Test("reconciliation skips malformed keys, non-comics and nonredundant overrides")
  func normalizationEdges() {
    let book = item.copy {
      $0.id = "book"
      $0.kind = .BOOK
    }
    let modes = ComicReaderModePreferences(seriesModesByKey: [
      "bad": .paged, " ::Series": .paged, "library::Series": .verticalScroll,
    ])
    let modePlan = buildComicReaderModeReconciliationPlan(
      preferences: modes, items: [item, book],
      itemOverridesByItemId: [item.id: .paged, book.id: .paged])
    #expect(modePlan.isEmpty)
    let directions = ComicReadingDirectionPreferences(seriesDirectionsByKey: [
      "bad": .ltr, " ::Series": .ltr, "library::Series": .rtl,
    ])
    let directionPlan = buildComicReadingDirectionReconciliationPlan(
      preferences: directions, items: [item, book],
      itemOverridesByItemId: [item.id: .ltr, book.id: .ltr])
    #expect(directionPlan.isEmpty)
    let cleared = buildComicReaderModeReconciliationPlan(
      preferences: ComicReaderModePreferences(), items: [item],
      itemOverridesByItemId: [item.id: .paged])
    #expect(cleared.itemOverrideUpdatesByItemId == [item.id: nil])
    #expect(!cleared.isEmpty)
  }
  @Test("in-memory display stores update immediately and preserve literal color names")
  func inMemory() {
    let display = ReaderDisplayPreferences()
    #expect(display.pageNumbers.isVisibleFlow.value)
    #expect(display.pageColor.pickFlow.value == ReaderPageColorPick(name: nil, isLoaded: true))
    display.pageNumbers.setVisible(visible: false)
    display.pageColor.setLastPicked(name: "Sepia")
    #expect(!display.pageNumbers.isVisibleFlow.value)
    #expect(display.pageColor.pickFlow.value.name == "Sepia")
    #expect(
      ReaderPageColorPick(name: "é", isLoaded: true)
        != ReaderPageColorPick(name: "e\u{301}", isLoaded: true))
    #expect(ComicReaderMode.verticalScroll.label == "Scroll")
    #expect(ComicReadingDirection.rtl.wordsLabel == "Right to left")
  }
  @Test("mode store ignores invalid names, illegal key encodings, wrong types and unrelated keys")
  func malformedModes() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let data = FlowBackedPreferencesDataStore()
    let store = UserDefaultsComicReaderModePreferencesStore(dataStore: data, scope: scope)
    data.emit(
      PreferencesSnapshot([
        "library_mode." + encodeComicPreferenceId("valid"): .string("Paged"),
        "library_mode." + encodeComicPreferenceId("invalid"): .string("paged"),
        "library_mode.!": .string("Paged"),
        "series_mode." + encodeComicPreferenceId("wrongType"): .boolean(true),
        "other": .string("Paged"),
      ]))
    let value = try await firstValue(store.preferencesFlow) { !$0.libraryModesById.isEmpty }
    #expect(value == ComicReaderModePreferences(libraryModesById: ["valid": .paged]))
  }
  @Test(
    "direction store ignores invalid names, illegal key encodings, wrong types and unrelated keys")
  func malformedDirections() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let data = FlowBackedPreferencesDataStore()
    let store = UserDefaultsComicReadingDirectionPreferencesStore(dataStore: data, scope: scope)
    data.emit(
      PreferencesSnapshot([
        "library_direction." + encodeComicPreferenceId("valid"): .string("RTL"),
        "library_direction." + encodeComicPreferenceId("invalid"): .string("rtl"),
        "library_direction.!": .string("RTL"),
        "series_direction." + encodeComicPreferenceId("wrongType"): .boolean(true),
        "other": .string("RTL"),
      ]))
    let value = try await firstValue(store.preferencesFlow) { !$0.libraryDirectionsById.isEmpty }
    #expect(value == ComicReadingDirectionPreferences(libraryDirectionsById: ["valid": .rtl]))
  }
}
