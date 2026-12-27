import CoreCommon
import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryBrowsePreferencesCodecAddedTest {
  @Test func knownLengthsSurviveBothSavedCopies() async throws {
    let known = LibraryFilterState(pages: .init(includeUnknown: false))
    let key = "library_filter_pages_kavita"
    try await withLibraryStore { fixture in
      let store = try await fixture.readyStore()
      try await store.setFilters(sourceType: .KAVITA, filters: known)
      let saved = try await librarySnapshot(fixture.dataStore)
      _ = try await libraryFirst(store.preferencesFlow) { $0.filtersBySource[.KAVITA] == known }
      #expect(saved.string(key) == "::0")
      #expect(saved.toLibraryBrowsePreferences().filtersBySource[.KAVITA] == known)
      #expect(fixture.startup.getString(key) == "::0")
      #expect(loadStartupLibraryBrowsePreferences(startupPreferences: fixture.startup).filtersBySource[.KAVITA] == known)
      try await store.setFilters(sourceType: .KAVITA, filters: .init(pages: .init(includeUnknown: true)))
      let cleared = try await librarySnapshot(fixture.dataStore)
      #expect(cleared.string(key) == nil && fixture.startup.getString(key) == nil)
    }
    for bad in ["::1", "::", "::00", "x::0", ":-1:0", "::0 "] {
      #expect(decodeLibraryPageRange(value: bad) == nil)
    }
  }

  @Test func reversedSortRoundTripsAndOldKeyStaysNatural() async throws {
    try await withLibraryStore { fixture in
      let store = try await fixture.readyStore()
      try await store.setSortMode(sourceType: .LOCAL, sortMode: .TITLE)
      let old = try await librarySnapshot(fixture.dataStore)
      #expect(old.boolean("library_sort_reversed_local") == nil)
      #expect(old.toLibraryBrowsePreferences().sortReversedBySource.isEmpty)
      try await store.setSortMode(sourceType: .KAVITA, sortMode: .LAST_READ, reversed: true)
      let saved = try await librarySnapshot(fixture.dataStore)
      #expect(saved.boolean("library_sort_reversed_kavita") == true)
      #expect(saved.toLibraryBrowsePreferences().sortReversedBySource == [.KAVITA: true])
      // The store also writes its startup copy on hearing its own saves. Wait for the second one:
      // until then a late echo of the first can still stand there.
      _ = try await libraryFirst(store.preferencesFlow) { $0.sortReversedBySource == [.KAVITA: true] }
      #expect(loadStartupLibraryBrowsePreferences(startupPreferences: fixture.startup).sortReversedBySource == [.KAVITA: true])
      try await store.setSortMode(sourceType: .KAVITA, sortMode: .AUTHOR, reversed: false)
      let natural = try await librarySnapshot(fixture.dataStore)
      #expect(natural.boolean("library_sort_reversed_kavita") == nil)
    }
  }

  @Test func missingGridKeyReadsLargeAndPickingSmallPersistsInBothStores() async throws {
    #expect(LibraryBrowsePreferences().gridCellSizeDp == 176)
    #expect(LibraryBrowseState().gridCellSizeDp == 176)
    try await withLibraryStore { fixture in
      let key = "library_grid_cell_size_dp"
      let store = try await fixture.readyStore()
      let empty = try await librarySnapshot(fixture.dataStore)
      #expect(empty.int(key) == nil)
      #expect(empty.toLibraryBrowsePreferences().gridCellSizeDp == 176)
      #expect(fixture.startup.getInt(key) == nil)
      #expect(loadStartupLibraryBrowsePreferences(startupPreferences: fixture.startup).gridCellSizeDp == 176)
      #expect(store.preferencesFlow.value.gridCellSizeDp == 176)

      try await store.setGridCellSizeDp(gridCellSizeDp: LibraryCoverSize.Small.cellSizeDp)
      let saved = try await librarySnapshot(fixture.dataStore)
      #expect(saved.int(key) == 96)
      #expect(saved.toLibraryBrowsePreferences().gridCellSizeDp == 96)
      #expect(fixture.startup.getInt(key) == 96)
      #expect(loadStartupLibraryBrowsePreferences(startupPreferences: fixture.startup).gridCellSizeDp == 96)
    }
  }

  private var fullWireValues: ModelStringMap<PreferenceValue> {
    [
      "library_filter_formats_kavita": .string("Q0Ja,RVBVQg"),
      "library_filter_libraries_kavita": .string("a2F2aXRhOmxpYnJhcnk6Ym9va3M"),
      "library_filter_file_locations_kavita": .string("TE9DQUw,U0VSVkVS"),
      "library_filter_reading_statuses_kavita": .string("RklOSVNIRUQ,SU5fUFJPR1JFU1M"),
      "library_filter_authors_kavita": .string("VXJzdWxhIEsuIExlIEd1aW4"),
      "library_filter_series_kavita": .string("RWFydGhzZWE"),
      "library_filter_publishers_kavita": .string("UGFybmFzc3Vz"),
      "library_filter_genres_kavita": .string("RmFudGFzeQ"),
      "library_filter_tags_kavita": .string("V2l6YXJk"),
      "library_filter_languages_kavita": .string("RW5nbGlzaA"),
      "library_filter_places_kavita": .string("SmFwYW4"),
      "library_filter_times_kavita": .string("MTkzMHM"),
      "library_filter_moods_kavita": .string("SG9wZWZ1bA"),
      "library_filter_pages_kavita": .string("150:300:1"),
      "library_sort_mode_kavita": .string("TITLE"),
      "library_sort_mode_local": .string("PAGES"),
      "library_filter_panels_kavita": .string("VGFn,Rm9ybWF0,UGFnZXM"),
      "library_filter_panels_known_kavita": .string(
        "Rm9ybWF0,TGlicmFyeQ,TG9jYXRpb24,UmVhZGluZ1N0YXR1cw,UGFnZXM,QXV0aG9y,U2VyaWVz,UHVibGlzaGVy,R2VucmU,VGFn,TGFuZ3VhZ2U,U2V0SW4,V2hlbg,TW9vZA"
      ),
      "library_grid_cell_size_dp": .int(96),
      "library_fade_read_items": .boolean(true),
      "library_cover_as_printed": .boolean(true),
    ]
  }
  private var full: LibraryBrowsePreferences {
    LibraryBrowsePreferences(
      filtersBySource: [
        .KAVITA: LibraryFilterState(
          formats: [.EPUB, .CBZ], libraries: ["kavita:library:books"],
          fileLocations: [.SERVER, .LOCAL],
          readingStatuses: [.IN_PROGRESS, .FINISHED],
          pages: LibraryPageRange(min: 150, max: 300, includeUnknown: true),
          authors: ["Ursula K. Le Guin"], series: ["Earthsea"], publishers: ["Parnassus"],
          genres: ["Fantasy"],
          tags: ["Wizard"], languages: ["English"], places: ["Japan"], times: ["1930s"],
          moods: ["Hopeful"]
        )
      ], sortsBySource: [.KAVITA: .TITLE, .LOCAL: .PAGES],
      filterPanelsBySource: [.KAVITA: [.Tag, .Format, .Pages]], gridCellSizeDp: 96,
      fadeReadItems: true, coverAsPrinted: true)
  }
  @Test func removedSourcePreferencesAreIgnored() {
    let stored = PreferencesSnapshot([
      "library_sort_mode_stump": .string("DATE_ADDED"),
      "library_filter_panels_stump": .string("Format,Tags"),
    ])
    #expect(stored.toLibraryBrowsePreferences() == PreferencesSnapshot().toLibraryBrowsePreferences())
    #expect(stored.string("library_sort_mode_stump") == "DATE_ADDED")
  }
  @Test("Added: full browse preferences round trip through persistent DataStore")
  func dataStoreRoundTrip() async throws {
    try await withLibraryStore { fixture in
      let expected = full
      try await fixture.dataStore.edit { mutable in
        for (source, filters) in expected.filtersBySource {
          mutable.writeFilterState(sourceType: source, filters: filters)
        }
        for (source, sort) in expected.sortsBySource {
          mutable.writeSortMode(sourceType: source, sortMode: sort)
        }
        for (source, panels) in expected.filterPanelsBySource {
          mutable.writeFilterPanels(sourceType: source, panels: panels)
        }
        mutable.writeGridCellSizeDp(gridCellSizeDp: expected.gridCellSizeDp)
        mutable.writeFadeReadItems(fadeReadItems: expected.fadeReadItems)
        mutable.writeCoverAsPrinted(coverAsPrinted: expected.coverAsPrinted)
      }
      let snapshot = try await librarySnapshot(fixture.dataStore)
      #expect(snapshot.toLibraryBrowsePreferences() == expected)
      #expect(snapshot.values == fullWireValues)
      #expect(snapshot.string("library_filter_pages_kavita") == "150:300:1")
      #expect(snapshot.string("library_filter_formats_kavita") == "Q0Ja,RVBVQg")
      #expect(snapshot.string("library_filter_panels_kavita") == "VGFn,Rm9ybWF0,UGFnZXM")
      #expect(snapshot.string("library_sort_mode_local") == "PAGES")
      #expect(snapshot.int("library_grid_cell_size_dp") == 96)
      #expect(snapshot.boolean("library_fade_read_items") == true)
      #expect(snapshot.boolean("library_cover_as_printed") == true)
      #expect(snapshot.string("library_filter_places_kavita") == "SmFwYW4")
      #expect(snapshot.string("library_filter_times_kavita") == "MTkzMHM")
      #expect(snapshot.string("library_filter_moods_kavita") == "SG9wZWZ1bA")
    }
  }
  @Test("Added: full browse preferences round trip through one committed startup batch")
  func startupRoundTrip() async throws {
    try await withLibraryStore { fixture in
      writeStartupLibraryBrowsePreferences(startupPreferences: fixture.startup, preferences: full)
      #expect(loadStartupLibraryBrowsePreferences(startupPreferences: fixture.startup) == full)
      #expect(fixture.startup.getString("library_filter_pages_kavita") == "150:300:1")
      #expect(fixture.startup.getString("library_filter_formats_kavita") == "Q0Ja,RVBVQg")
      #expect(fixture.startup.getString("library_filter_panels_kavita") == "VGFn,Rm9ybWF0,UGFnZXM")
      #expect(fixture.startup.getInt("library_grid_cell_size_dp") == 96)
      #expect(fixture.startup.getBoolean("library_cover_as_printed") == true)
      let recording = LibraryRecordingStartupPreferences()
      writeStartupLibraryBrowsePreferences(startupPreferences: recording, preferences: full)
      #expect(recording.commits.value == 1)
      #expect(recording.values.value.values == fullWireValues)
      #expect(loadStartupLibraryBrowsePreferences(startupPreferences: recording) == full)
    }
  }
  @Test("Added: defaults remove sort, grid, panels and false flags from both stores")
  func removesDefaults() async throws {
    try await withLibraryStore { fixture in
      try await fixture.dataStore.edit {
        $0.writeSortMode(sourceType: .KAVITA, sortMode: .TITLE)
        $0.writeFilterPanels(sourceType: .KAVITA, panels: [.Format, .Tag])
        $0.writeGridCellSizeDp(gridCellSizeDp: 96)
        $0.writeFadeReadItems(fadeReadItems: true)
        $0.writeCoverAsPrinted(coverAsPrinted: true)
      }
      #expect(!(try await librarySnapshot(fixture.dataStore)).values.isEmpty)
      try await fixture.dataStore.edit {
        $0.writeSortMode(sourceType: .KAVITA, sortMode: defaultLibrarySortMode)
        $0.writeFilterPanels(
          sourceType: .KAVITA, panels: defaultVisibleLibraryFilterPanels(.KAVITA))
        $0.writeGridCellSizeDp(gridCellSizeDp: defaultLibraryGridCellSizeDp)
        $0.writeFadeReadItems(fadeReadItems: false)
        $0.writeCoverAsPrinted(coverAsPrinted: false)
      }
      #expect(try await librarySnapshot(fixture.dataStore).values.isEmpty)
      writeStartupLibraryBrowsePreferences(startupPreferences: fixture.startup, preferences: full)
      writeStartupLibraryBrowsePreferences(
        startupPreferences: fixture.startup, preferences: LibraryBrowsePreferences())
      // Removing every key may leave no persistent domain at all; either way nothing is stored.
      let storedStartup: [String: Any] =
        UserDefaults(suiteName: fixture.startupSuite)?.persistentDomain(forName: fixture.startupSuite)
        ?? [:]
      #expect(storedStartup.isEmpty)
      // Kotlin deliberately retains the known-panel marker for an explicitly present default list.
      writeStartupLibraryBrowsePreferences(
        startupPreferences: fixture.startup,
        preferences: LibraryBrowsePreferences(filterPanelsBySource: [
          .KAVITA: defaultVisibleLibraryFilterPanels(.KAVITA)
        ]))
      #expect(fixture.startup.getString("library_filter_panels_kavita") == nil)
      #expect(fixture.startup.getString("library_filter_panels_known_kavita") != nil)
    }
  }
  @Test(
    "Added: panels unknown when saved join at their default position, hidden known panels stay hidden"
  )
  func newlyIntroducedPanels() {
    let defaults: [LibraryFilterPanel] = [.Format, .Author, .SetIn, .When, .Mood, .Tag]
    #expect(
      libraryFilterPanelsWithNew(
        saved: [.Tag, .Format, .Format], defaults: defaults,
        knownNames: ["Format", "Author", "Tag"]) == [.Tag, .Format, .SetIn, .When, .Mood])
    #expect(
      libraryFilterPanelsWithNew(saved: [.Tag], defaults: [.SetIn, .Tag], knownNames: ["Tag"]) == [
        .SetIn, .Tag,
      ])
  }
  @Test("Added: codec trims, folds for dedupe, sorts and uses unpadded URL Base64")
  func encodedValues() {
    var values = MutablePreferences()
    values.writeFilterState(
      sourceType: .LOCAL, filters: LibraryFilterState(tags: [" z ", "A", "a", "b", " ", "ÿ?"]))
    #expect(values.snapshot.string("library_filter_tags_local") == "QQ,Yg,eg,w78_")
    #expect(
      values.snapshot.toLibraryBrowsePreferences().filtersBySource[.LOCAL]?.tags == [
        "A", "b", "z", "ÿ?",
      ])
    #expect(
      values.snapshot.toLibraryBrowsePreferences().filtersBySource[.LOCAL].map { Array($0.tags) }
        == ["A", "b", "z", "ÿ?"])
  }
  @Test(
    "Added: malformed and unknown stored values are ignored and old panels receive new defaults")
  func malformed() {
    let snapshot = PreferencesSnapshot([
      "library_filter_tags_local": .string("@@,QQ,QQ, ,Yg"),
      "library_filter_formats_local": .string("R09ORQ,RVBVQg"),
      "library_sort_mode_local": .string("GONE"),
      "library_filter_pages_local": .string("::1"),
      "library_filter_panels_grimmory": .string("Rm9ybWF0,VGFn"),
      "library_grid_cell_size_dp": .int(200),
    ])
    let value = snapshot.toLibraryBrowsePreferences()
    #expect(value.filtersBySource[.LOCAL]?.tags == ["A", "b"])
    #expect(value.filtersBySource[.LOCAL]?.formats == [.EPUB])
    #expect(value.filtersBySource[.LOCAL]?.pages == nil)
    #expect(value.sortsBySource[.LOCAL] == nil)
    #expect(value.gridCellSizeDp == 176)
    #expect(value.filterPanelsBySource[.GRIMMORY]?.contains(.SetIn) == true)
    #expect(value.filterPanelsBySource[.GRIMMORY]?.contains(.When) == true)
    #expect(value.filterPanelsBySource[.GRIMMORY]?.contains(.Mood) == true)
  }
}
func librarySnapshot(_ store: any PreferencesDataStore) async throws -> PreferencesSnapshot {
  var iterator = store.data.makeAsyncIterator()
  return try #require(await iterator.next())
}
final class LibraryRecordingStartupPreferences: StartupPreferences {
  let values = CurrentValueFlow(PreferencesSnapshot())
  let commits = CurrentValueFlow(0)
  func getString(_ key: String) -> String? { values.value.string(key) }
  func getInt(_ key: String) -> Int32? { values.value.int(key) }
  func getBoolean(_ key: String) -> Bool? { values.value.boolean(key) }
  func commit(_ edit: StartupPreferencesEdit) -> Bool {
    values.update { snapshot in
      var mutable = MutablePreferences(snapshot)
      for change in edit.changes {
        switch change {
        case .putString(let key, let value): mutable[key] = .string(value)
        case .putInt(let key, let value): mutable[key] = .int(value)
        case .putBoolean(let key, let value): mutable[key] = .boolean(value)
        case .remove(let key): mutable[key] = nil
        }
      }
      snapshot = mutable.snapshot
    }
    commits.update { $0 += 1 }
    return true
  }
  func putStringCommitted(_ value: String, forKey key: String) -> Bool {
    commit(StartupPreferencesEdit([.putString(key: key, value: value)]))
  }
  func putStringApplied(_ value: String, forKey key: String) {
    _ = putStringCommitted(value, forKey: key)
  }
}
