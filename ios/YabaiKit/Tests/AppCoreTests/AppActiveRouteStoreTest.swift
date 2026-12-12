@testable import AppCore
import CoreCommon
import CoreModel
import Foundation
import Testing

private struct RouteSuite {
  let name = "unified_reader_active_route.test.\(UUID().uuidString)"
  var defaults: UserDefaults? { UserDefaults(suiteName: name) }
  func store() -> SharedPreferencesAppActiveRouteStore {
    SharedPreferencesAppActiveRouteStore(preferences: UserDefaultsStartupPreferences(suiteName: name))
  }
  func clean() { defaults?.removePersistentDomain(forName: name) }
}

struct AppActiveRouteStoreTest {
  private let seriesKeys: ModelOrderedMap<SourceType, String> = [.KAVITA: "kavita:library:1::12"]

  @Test func kavitaSeriesSelectionRoundTripsUsingTheExistingPreferenceKey() {
    let suite = RouteSuite()
    defer { suite.clean() }
    let snapshot = AppActiveRouteSnapshot(
      topLevel: .Library, selectedSource: .KAVITA, selectedSeriesKeys: seriesKeys)
    suite.store().save(snapshot: snapshot)
    #expect(suite.defaults?.string(forKey: "selected_series_key_KAVITA") == seriesKeys[.KAVITA])
    #expect(suite.store().restore() == snapshot)
  }

  @Test func routeWrittenBy0_48_0RestoresKavitaSelectionAndPreservesBlankValues() throws {
    let suite = RouteSuite()
    defer { suite.clean() }
    let defaults = try #require(suite.defaults)
    defaults.set(true, forKey: "has_snapshot")
    defaults.set("Library", forKey: "top_level")
    defaults.set("GRIMMORY", forKey: "selected_source")
    defaults.set("", forKey: "selected_series_key_KAVITA")
    let restored = suite.store().restore()
    #expect(restored?.selectedSource == .GRIMMORY)
    #expect(restored?.selectedSeriesKeys == [.KAVITA: ""])
    var switched = try #require(restored)
    switched.selectedSource = .KAVITA
    suite.store().save(snapshot: switched)
    #expect(defaults.string(forKey: "selected_series_key_KAVITA") == "")
    #expect(suite.store().restore() == switched)
  }

  @Test func clearingTheKavitaSelectionRemovesItsPreferenceKey() {
    let suite = RouteSuite()
    defer { suite.clean() }
    let store = suite.store()
    var snapshot = AppActiveRouteSnapshot(
      topLevel: .Library, selectedSource: .GRIMMORY, selectedSeriesKeys: seriesKeys)
    store.save(snapshot: snapshot)
    snapshot.selectedSeriesKeys[.KAVITA] = nil
    store.save(snapshot: snapshot)
    #expect(suite.defaults?.object(forKey: "selected_series_key_KAVITA") == nil)
    #expect(suite.store().restore() == snapshot)
    snapshot.selectedSeriesKeys = [:]
    store.save(snapshot: snapshot)
    #expect(suite.store().restore()?.selectedSeriesKeys == [:])
  }
}

struct AppActiveRouteStoreAddedTest {
  private let item = ReadableItem(
    id: "kavita:item:42", sourceType: .KAVITA, libraryId: "kavita:library:1", remoteId: "42",
    isLocalImport: true, remoteFileId: "file:4", remoteFileType: "12", title: "Akira 001", format: .CBZ,
    kind: .COMIC, pageCount: 48, coverUrl: "/covers/42", seriesCoverUrl: "/covers/12",
    description: "Neo-Tokyo", addedAtEpochMillis: 1_731_731_123_456, issueCount: 6,
    bookMetadata: BookMetadata(
      author: "Otomo", authors: ["Otomo", "Translator"], seriesName: "Akira", publishers: ["Kodansha"],
      genres: ["Science fiction"], tags: ["City"], languages: ["ja", "en"]),
    comicMetadata: ComicMetadata(
      series: "Akira", issueTitle: "The Beginning", volume: "1", issueNumber: "001",
      writers: ["Otomo"], pencillers: ["Otomo"], publishers: ["Kodansha"],
      genres: ["Cyberpunk"], tags: ["Tokyo"], languages: ["ja"]))

  @Test func everyRouteFieldAndMetadataRoundTripAcrossStoreInstances() throws {
    let suite = RouteSuite()
    defer { suite.clean() }
    var keys = ModelOrderedMap<SourceType, String>()
    for source in SourceType.allCases where source.profile.seriesGrouping != nil {
      keys[source] = source.remoteLibraryId("1") + "::12"
    }
    keys[.GRIMMORY] = "second"
    let snapshot = AppActiveRouteSnapshot(
      topLevel: .Journal, selectedSource: .KAVITA, selectedSeriesKeys: keys, readerItemId: item.id,
      readerFormat: item.format, readerFallbackItem: item)
    let store = suite.store()
    store.save(snapshot: snapshot)
    #expect(suite.store().restore() == snapshot)
    #expect(suite.defaults?.string(forKey: "selected_series_key_GRIMMORY") == "second")
    let encoded = try #require(suite.defaults?.string(forKey: "reader_fallback_item"))
    let object = try #require(JSONSerialization.jsonObject(with: Data(encoded.utf8)) as? [String: Any])
    #expect(object["sourceType"] as? String == "KAVITA")
    #expect((object["comicMetadata"] as? [String: Any])?["pencillers"] as? [String] == ["Otomo"])
    store.save(snapshot: .init(topLevel: .Lists, selectedSource: .LOCAL))
    for key in ["reader_item_id", "reader_format", "reader_fallback_item", "selected_series_key_GRIMMORY"] {
      #expect(suite.defaults?.object(forKey: key) == nil)
    }
  }

  @Test func missingOrUnknownRequiredEnumDropsRouteAndOptionalFormatDropsOnlyFormat() throws {
    let suite = RouteSuite()
    defer { suite.clean() }
    let defaults = try #require(suite.defaults)
    #expect(suite.store().restore() == nil)
    defaults.set(true, forKey: "has_snapshot")
    defaults.set("KAVITA", forKey: "selected_source")
    #expect(suite.store().restore() == nil)
    defaults.set("library", forKey: "top_level")
    #expect(suite.store().restore() == nil)
    defaults.set("Library", forKey: "top_level")
    defaults.set("UNKNOWN", forKey: "selected_source")
    #expect(suite.store().restore() == nil)
    defaults.set("LOCAL", forKey: "selected_source")
    defaults.set("UNKNOWN", forKey: "reader_format")
    #expect(suite.store().restore() == AppActiveRouteSnapshot(topLevel: .Library, selectedSource: .LOCAL))
  }

  @Test func fallbackJsonPreservesNullsAndOnlyTheAndroidRouteFields() throws {
    let suite = RouteSuite()
    defer { suite.clean() }
    var extra = item
    extra.remoteId = nil
    extra.publishedYear = 1982
    extra.bookMetadata?.moods = ["Tense"]
    extra.bookMetadata?.shelves = ["Read"]
    extra.comicMetadata?.locations = ["Tokyo"]
    suite.store().save(snapshot: .init(topLevel: .Library, selectedSource: .KAVITA, readerFallbackItem: extra))
    let encoded = try #require(suite.defaults?.string(forKey: "reader_fallback_item"))
    let json = try #require(JSONSerialization.jsonObject(with: Data(encoded.utf8)) as? [String: Any])
    #expect(json["remoteId"] is NSNull)
    #expect(json["publishedYear"] == nil)
    var expected = item
    expected.remoteId = nil
    #expect(suite.store().restore()?.readerFallbackItem == expected)
  }

  @Test func fallbackUsesDefaultKindAndFiltersBlankMetadataAndMalformedItems() throws {
    let suite = RouteSuite()
    defer { suite.clean() }
    suite.store().save(snapshot: .init(topLevel: .Library, selectedSource: .LOCAL))
    let defaults = try #require(suite.defaults)
    defaults.set("""
      {"id":"1","sourceType":"LOCAL","libraryId":"books","title":" Book ","format":"PDF",
       "kind":"future","pageCount":"34","description":"  ","bookMetadata":{"authors":[" A ","","B"]}}
      """, forKey: "reader_fallback_item")
    let restored = try #require(suite.store().restore()?.readerFallbackItem)
    #expect(restored.kind == .BOOK)
    #expect(restored.title == " Book ")
    #expect(restored.pageCount == 34)
    #expect(restored.description == nil)
    #expect(restored.bookMetadata?.authors == [" A ", "B"])
    for value in ["{", "{}", #"{"id":"1","sourceType":"UNKNOWN","libraryId":"a","title":"B","format":"PDF"}"#] {
      defaults.set(value, forKey: "reader_fallback_item")
      #expect(suite.store().restore() == AppActiveRouteSnapshot(topLevel: .Library, selectedSource: .LOCAL))
    }
  }

  @Test func fallbackUsesAndroidNumberConversionsAndKeepsLargeIntegerTimestamps() throws {
    let suite = RouteSuite()
    defer { suite.clean() }
    suite.store().save(snapshot: .init(topLevel: .Library, selectedSource: .LOCAL))
    let defaults = try #require(suite.defaults)
    defaults.set("""
      {"id":"1","sourceType":"LOCAL","libraryId":"books","title":"A","format":"CBR",
       "issueCount":4294967297,"pageCount":"4294967297","addedAtEpochMillis":9007199254740993}
      """, forKey: "reader_fallback_item")
    let restored = try #require(suite.store().restore()?.readerFallbackItem)
    #expect(restored.kind == .COMIC)
    #expect(restored.issueCount == 1)
    #expect(restored.pageCount == Int(Int32.max))
    #expect(restored.addedAtEpochMillis == 9_007_199_254_740_993)
  }

  @Test func unchangedSnapshotSkipsWriteAndLiteralIdsAndSeriesKeysRemainDistinct() {
    let suite = RouteSuite()
    defer { suite.clean() }
    let store = suite.store()
    var route = AppActiveRouteSnapshot(
      topLevel: .Library, selectedSource: .LOCAL, selectedSeriesKeys: [.LOCAL: "é"], readerItemId: "é")
    store.save(snapshot: route)
    suite.defaults?.set("Lists", forKey: "top_level")
    store.save(snapshot: route)
    #expect(suite.defaults?.string(forKey: "top_level") == "Lists")
    #expect(store.restore() == route)
    route.readerItemId = "e\u{301}"
    store.save(snapshot: route)
    #expect(suite.store().restore() == route)
    route.selectedSeriesKeys[.LOCAL] = "e\u{301}"
    store.save(snapshot: route)
    #expect(suite.store().restore() == route)
  }

  @Test func restoredReaderUsesFallbackUntilCatalogArrivesAndRetainsOnlyCurrentSeries() throws {
    let key = try #require(item.seriesGroupKey())
    let keys: ModelOrderedMap<SourceType, String> = [.KAVITA: key, .GRIMMORY: "other"]
    var state = AppUiState(
      topLevel: .Settings, selectedSource: .LOCAL, selectedItemId: item.id, activeReader: .PDF,
      selectedReaderOpenMode: .StartFromBeginning, items: [item], selectedSeriesKeys: keys,
      readerCompletionState: .init(itemId: item.id, nextItemId: nil))
    let snapshot = state.toActiveRouteSnapshot()
    #expect(snapshot == .init(
      topLevel: .Settings, selectedSource: .KAVITA, selectedSeriesKeys: keys,
      readerItemId: item.id, readerFormat: .CBZ, readerFallbackItem: item))
    state.items = []
    let cold = state.withActiveRouteSnapshot(snapshot)
    #expect(cold.topLevel == .Library)
    #expect(cold.selectedSource == .KAVITA)
    #expect(cold.activeReader == .CBZ)
    #expect(cold.selectedItemId == item.id)
    #expect(cold.selectedReaderItem == item)
    #expect(cold.selectedReaderOpenMode == .Default)
    #expect(cold.readerCompletionState == nil)
    #expect(cold.selectedSeriesKeys == [.KAVITA: key])
    var revised = item
    revised.title = "Updated"
    state.hydratedSources = [.KAVITA]
    state.items = [revised]
    let warm = state.withActiveRouteSnapshot(snapshot)
    #expect(warm.selectedReaderItem == nil)
    #expect(warm.selectedItem == revised)
    #expect(warm.selectedSeriesKeys == [.KAVITA: key])
    #expect(retainedSeriesKeys(
      seriesKeys: keys, selectedSource: .KAVITA, items: [persistenceItem()], hydratedSources: [.KAVITA]).isEmpty)
    #expect(retainedSeriesKeys(
      seriesKeys: keys, selectedSource: .LOCAL, items: [], hydratedSources: []).isEmpty)
  }

  @Test func mismatchedReaderDoesNotReopenOrDisplaceTheStartupSource() {
    var state = AppUiState(sourceOrder: [.LOCAL], selectedItemId: item.id, items: [item])
    #expect(state.toActiveRouteSnapshot().readerFallbackItem == nil)
    var snapshot = AppActiveRouteSnapshot(
      topLevel: .Lists, selectedSource: .KAVITA, readerItemId: item.id, readerFormat: .PDF,
      readerFallbackItem: item)
    let restored = state.withActiveRouteSnapshot(snapshot)
    #expect(restored.topLevel == .Lists)
    #expect(restored.activeReader == nil)
    #expect(restored.selectedSource == .LOCAL)
    #expect(restored.selectedItemId == nil)
    state.sourceOrder = []
    snapshot.readerItemId = "missing"
    snapshot.readerFormat = .CBZ
    #expect(state.withActiveRouteSnapshot(snapshot).activeReader == nil)
    #expect(state.withActiveRouteSnapshot(snapshot).selectedSource == SourceType.allCases.first)
  }
}
