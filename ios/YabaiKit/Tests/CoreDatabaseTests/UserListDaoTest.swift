import CoreModel
import Foundation
import GRDB
import Testing

@testable import CoreDatabase

struct UserListDaoTest {
  @Test("added books go to the end and a book already there keeps its place")
  func test1() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = UserListDao(database: database)
    try await dao.upsertList(list: list(id: "list:a"))

    try await dao.addEntries(
      listId: "list:a", entries: [entry(itemId: "b1"), entry(itemId: "b2")], atEpochMillis: 5)
    try await dao.addEntries(
      listId: "list:a", entries: [entry(itemId: "b2"), entry(itemId: "b3")], atEpochMillis: 6)

    expectEqual(["b1", "b2", "b3"], try await dao.getEntries(listId: "list:a").map { $0.itemId })
    expectEqual([0, 1, 2], try await dao.getEntries(listId: "list:a").map { $0.position })
    expectEqual(6, try await dao.getList(listId: "list:a")?.updatedAtEpochMillis)

  }
  @Test("reorder rewrites positions and keeps books it was not given after them")
  func test2() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = UserListDao(database: database)
    try await dao.upsertList(list: list(id: "list:a"))

    try await dao.addEntries(
      listId: "list:a", entries: [entry(itemId: "b1"), entry(itemId: "b2"), entry(itemId: "b3")],
      atEpochMillis: 5)

    try await dao.reorder(listId: "list:a", orderedItemIds: ["b3", "b1"], atEpochMillis: 7)

    expectEqual(["b3", "b1", "b2"], try await dao.getEntries(listId: "list:a").map { $0.itemId })
    expectEqual([0, 1, 2], try await dao.getEntries(listId: "list:a").map { $0.position })

  }
  @Test("deleting a list deletes its books and leaves other lists alone")
  func test3() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = UserListDao(database: database)
    try await dao.upsertList(list: list(id: "list:a"))

    try await dao.upsertList(list: list(id: "list:b"))
    try await dao.addEntries(listId: "list:a", entries: [entry(itemId: "b1")], atEpochMillis: 5)
    try await dao.addEntries(listId: "list:b", entries: [entry(itemId: "b1")], atEpochMillis: 5)

    try await dao.deleteList(listId: "list:a")

    expectNil(try await dao.getList(listId: "list:a"))
    expectEqual([], try await dao.getEntries(listId: "list:a"))
    expectEqual(["b1"], try await dao.getEntries(listId: "list:b").map { $0.itemId })

  }
  @Test("a built-in list inserted when missing does not overwrite the saved one")
  func test4() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = UserListDao(database: database)
    try await dao.upsertList(list: list(id: "list:a"))

    try await dao.upsertList(
      list: list(id: "list:want-to-read").copy {
        $0.name = "Want to read"
        $0.hideFinished = true
      })

    try await dao.insertListIfMissing(
      list: list(id: "list:want-to-read").copy {
        $0.name = "Want to read"
        $0.hideFinished = false
      })

    expectEqual(true, try await dao.getList(listId: "list:want-to-read")?.hideFinished)

  }
}
