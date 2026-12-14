import CoreModel
import Foundation
import Testing

@testable import CoreCommon

struct LibraryPreferencesAdditionsTest {
  @Test("Added: a startup apply batch is immediately visible through the preferences protocol")
  func appliedStartupBatch() {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let preferences: any StartupPreferences = fixture.startup
    preferences.putStringApplied("keep", forKey: "unrelated")
    preferences.apply(StartupPreferencesEdit([
      .putBoolean(key: "present", value: true),
      .putString(key: "selection", value: "first"),
      .putString(key: "selection", value: ""),
      .putInt(key: "previous", value: 1),
      .remove(key: "previous"),
    ]))
    let reopened = fixture.startup
    #expect(reopened.getBoolean("present") == true)
    #expect(reopened.getString("selection") == "")
    #expect(reopened.getInt("previous") == nil)
    #expect(reopened.getString("unrelated") == "keep")
  }

  @Test("Added: Int32 preference values keep type, equality and hashing")
  func typedIntegers() {
    let values: ModelStringMap<PreferenceValue> = [
      "min": .int(.min), "max": .int(.max), "zero": .int(0), "bool": .boolean(false),
      "string": .string("0"),
    ]
    let snapshot = PreferencesSnapshot(values)
    #expect(snapshot.int("min") == .min)
    #expect(snapshot.int("max") == .max)
    #expect(snapshot.int("zero") == 0)
    #expect(snapshot.int("missing") == nil)
    #expect(snapshot.int("bool") == nil)
    #expect(snapshot.int("string") == nil)
    #expect(snapshot.string("zero") == nil)
    #expect(snapshot.boolean("zero") == nil)
    #expect(Set([PreferenceValue.int(0), .int(0), .boolean(false), .string("0")]).count == 3)
    #expect(PreferencesSnapshot(values) == snapshot)
    #expect(Set([snapshot, PreferencesSnapshot(values)]).count == 1)
  }
  @Test("Added: integer DataStore entries survive reopening and coexist with existing types")
  func persistedIntegers() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    try await fixture.dataStore.edit {
      $0["min"] = .int(.min)
      $0["max"] = .int(.max)
      $0["zero"] = .int(0)
      $0["name"] = .string("book")
      $0["flag"] = .boolean(true)
    }
    let snapshot = try await firstValue(fixture.dataStore.data) { _ in true }
    #expect(snapshot.int("min") == .min)
    #expect(snapshot.int("max") == .max)
    #expect(snapshot.int("zero") == 0)
    #expect(snapshot.string("name") == "book")
    #expect(snapshot.boolean("flag") == true)
    #expect(snapshot.values.keys == ["min", "max", "zero", "name", "flag"])
    let entries =
      UserDefaults(suiteName: fixture.suiteName)?.persistentDomain(forName: fixture.suiteName)?[
        "entries"] as? [[String: Any]]
    #expect(entries?.first?["int"] as? Int32 == .min)
    try await fixture.dataStore.edit {
      $0["zero"] = .string("replaced")
      $0["max"] = nil
    }
    let next = try await firstValue(fixture.dataStore.data) { _ in true }
    #expect(next.int("zero") == nil)
    #expect(next.string("zero") == "replaced")
    #expect(next.int("max") == nil)
  }
  @Test("Added: startup batch applies changes in order and preserves unrelated values")
  func startupBatch() {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let startup = fixture.startup
    #expect(startup.getInt("missing") == nil)
    #expect(startup.getBoolean("missing") == nil)
    startup.putStringCommitted("keep", forKey: "unrelated")
    #expect(
      startup.commit(
        StartupPreferencesEdit([
          .putString(key: "same", value: "first"),
          .putInt(key: "same", value: 140),
          .remove(key: "same"),
          .putBoolean(key: "same", value: false),
          .putInt(key: "min", value: .min),
          .putInt(key: "max", value: .max),
          .putBoolean(key: "true", value: true),
          .putString(key: "deleted", value: "gone"),
          .remove(key: "deleted"),
        ])))
    let reopened = fixture.startup
    #expect(reopened.getString("unrelated") == "keep")
    #expect(reopened.getBoolean("same") == false)
    #expect(reopened.getInt("same") == nil)
    #expect(reopened.getBoolean("min") == nil)
    #expect(reopened.getInt("unrelated") == nil)
    #expect(reopened.getBoolean("true") == true)
    #expect(reopened.getInt("min") == .min)
    #expect(reopened.getInt("max") == .max)
    #expect(reopened.getString("deleted") == nil)
    #expect(reopened.commit(StartupPreferencesEdit()))
    #expect(reopened.getInt("max") == .max)
  }
  @Test("Added: concurrent startup batches do not lose other batches' keys")
  func concurrentBatches() async {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    await withTaskGroup(of: Void.self) { group in
      for index in 0..<20 {
        group.addTask {
          fixture.startup.commit(
            StartupPreferencesEdit([.putInt(key: "key\(index)", value: Int32(index))]))
        }
      }
    }
    for index in 0..<20 { #expect(fixture.startup.getInt("key\(index)") == Int32(index)) }
  }
  @Test(
    "Added: startup batches keep string writes made beside them (review P2, slice 15)",
    arguments: [false, true])
  func batchesBesideStringWrites(committed: Bool) async {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let startup = fixture.startup
    await withTaskGroup(of: Void.self) { group in
      group.addTask {
        for index in 0..<100 {
          startup.commit(
            StartupPreferencesEdit([
              .putInt(key: "size", value: Int32(index)), .putBoolean(key: "flag", value: index % 2 == 0),
            ]))
        }
      }
      group.addTask {
        for index in 0..<100 {
          if committed {
            startup.putStringCommitted("saved", forKey: "legacy-\(index)")
          } else {
            startup.putStringApplied("saved", forKey: "legacy-\(index)")
          }
        }
      }
    }
    for index in 0..<100 { #expect(startup.getString("legacy-\(index)") == "saved") }
    #expect(startup.getInt("size") == 99)
    #expect(startup.getBoolean("flag") == false)
  }
}
