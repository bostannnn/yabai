import CoreModel
import Foundation
import GRDB
import Testing

@testable import CoreDatabase

struct ListPreferenceDaoTest {
  @Test("pins keep the order they were made in, a hide unpins, and opening keeps both")
  func test1() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = ListPreferenceDao(database: database)

    try await dao.setPinned(listIds: ["a"], pinned: true, atEpochMillis: 100)
    try await dao.setPinned(listIds: ["c", "b", "a"], pinned: true, atEpochMillis: 200)
    try await dao.markOpened(listId: "b", atEpochMillis: 300)
    try await dao.setHidden(listIds: ["c"], hidden: true)

    let rows = try await dao.getPreferences(listIds: ["a", "b", "c"]).byListID()
    expectEqual(100, rows["a"]!.pinnedAtEpochMillis)
    expectEqual(201, rows["b"]!.pinnedAtEpochMillis)
    expectEqual(300, rows["b"]!.openedAtEpochMillis)
    expectEqual(nil, rows["c"]!.pinnedAtEpochMillis)
    expectEqual(true, rows["c"]!.hidden)

    try await dao.setPinned(listIds: ["c"], pinned: true, atEpochMillis: 400)
    expectEqual(false, try await dao.getPreferences(listIds: ["c"]).only().hidden)

  }
  @Test("a setting is replaced by its key")
  func test2() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = ListPreferenceDao(database: database)

    try await dao.upsertSetting(setting: ListSettingEntity(key: "show:finished", value: "Fold"))
    try await dao.upsertSetting(setting: ListSettingEntity(key: "show:finished", value: "Hide"))

    expectEqual(
      [ListSettingEntity(key: "show:finished", value: "Hide")],
      try await dao.observeSettings().firstValue())

  }
}
