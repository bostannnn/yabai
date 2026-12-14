import CoreModel
import Foundation
import GRDB
import Testing

@testable import CoreDatabase

struct ServerListDaoTest {
  @Test("a refresh replaces only its own source's lists and books")
  func test1() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = ServerListDao(database: database)

    try await dao.replaceSource(
      sourceType: "GRIMMORY", lists: [shelf(id: "g:1"), shelf(id: "g:2")],
      items: [item(listId: "g:1", itemId: "b1"), item(listId: "g:2", itemId: "b2")])
    try await dao.upsertList(list: shelf(id: "k:1", sourceType: "KAVITA"))
    try await dao.upsertItems(items: [item(listId: "k:1", itemId: "k-book")])

    try await dao.replaceSource(
      sourceType: "GRIMMORY", lists: [shelf(id: "g:2", name: "Renamed")],
      items: [item(listId: "g:2", itemId: "b3")])

    expectNil(try await dao.getList(listId: "g:1"))
    expectEqual([], try await dao.getItems(listId: "g:1"))
    expectEqual("Renamed", try await dao.getList(listId: "g:2")?.name)
    expectEqual(["b3"], try await dao.getItems(listId: "g:2").map { $0.itemId })
    expectEqual(["k-book"], try await dao.getItems(listId: "k:1").map { $0.itemId })

  }
  @Test("added books go after the others and one already there keeps its place")
  func test2() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = ServerListDao(database: database)

    try await dao.upsertList(list: shelf(id: "g:1"))
    try await dao.addItems(listId: "g:1", itemIds: ["b1", "b2"])
    try await dao.addItems(listId: "g:1", itemIds: ["b2", "b3", "b3"])

    expectEqual(["b1", "b2", "b3"], try await dao.getItems(listId: "g:1").map { $0.itemId })
    expectEqual([0, 1, 2], try await dao.getItems(listId: "g:1").map { $0.position })

  }
  @Test("deleting a list takes its books with it")
  func test3() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = ServerListDao(database: database)

    try await dao.upsertList(list: shelf(id: "g:1"))
    try await dao.addItems(listId: "g:1", itemIds: ["b1"])

    try await dao.deleteList(listId: "g:1")

    expectNil(try await dao.getList(listId: "g:1"))
    expectEqual([], try await dao.getItems(listId: "g:1"))

  }
}
