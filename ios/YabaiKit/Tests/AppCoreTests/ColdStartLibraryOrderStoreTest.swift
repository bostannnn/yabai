import AppCore
import CoreCommon
import CoreModel
import Foundation
import Testing

final class ColdStartLibraryOrderStoreTest {
  private let suite = UUID().uuidString
  private var store: SharedPreferencesColdStartLibraryOrderStore {
    .init(preferences: UserDefaultsStartupPreferences(suiteName: suite))
  }
  deinit { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
  @Test("saves and restores ordered ids per source") func savesAndRestoresOrderedIdsPerSource() {
    store.save(sourceType: .KAVITA, orderedItemIds: ["k-3", "k-1", "k-2"])
    store.save(sourceType: .GRIMMORY, orderedItemIds: ["s-9"])
    #expect(store.restore(sourceType: .KAVITA) == ["k-3", "k-1", "k-2"])
    #expect(store.restore(sourceType: .GRIMMORY) == ["s-9"])
    #expect(store.restore(sourceType: .LOCAL).isEmpty)
  }
  @Test("caps the number of persisted ids and drops blanks and duplicates")
  func capsTheNumberOfPersistedIdsAndDropsBlanksAndDuplicates() {
    let ids =
      ["first", "", "first"] + (0..<(COLD_START_LIBRARY_ORDER_LIMIT + 50)).map { "id-\($0)" }
    store.save(sourceType: .KAVITA, orderedItemIds: ids)
    let restored = store.restore(sourceType: .KAVITA)
    #expect(restored.count == COLD_START_LIBRARY_ORDER_LIMIT)
    #expect(restored.first == "first")
    #expect(distinctText(restored) == restored)
  }
  @Test("latest save overwrites previous order for a source")
  func latestSaveOverwritesPreviousOrderForASource() {
    store.save(sourceType: .KAVITA, orderedItemIds: ["a", "b"])
    store.save(sourceType: .KAVITA, orderedItemIds: ["c"])
    #expect(store.restore(sourceType: .KAVITA) == ["c"])
  }
  @Test func addedRoundTripUsesSourceNameAndLiteralOrderedIDs() {
    let ids = ["é", "e\u{301}", " keep "]
    store.save(
      sourceType: .GRIMMORY, orderedItemIds: ids + ["é", "  ", "bad\nline", "bad\r\nline"])
    #expect(store.restore(sourceType: .GRIMMORY).map(textKey) == ids.map(textKey))
    #expect(
      UserDefaultsStartupPreferences(suiteName: suite).getString("GRIMMORY")
        == ids.joined(separator: "\n"))
  }
}
