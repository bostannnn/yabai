import CoreDatabase
import CoreModel
import FeatureReaderComics
import Foundation
import Testing
@testable import DataLocal

struct LocalImportRecoveryTests {
  @Test("Colliding PDF names keep separate files and IDs across cold imports and removal")
  func collidingNames() async throws {
    let folders = try LocalTestFolders(), dao = RepositoryImportedComicArchiveDao()
    let first = folders.repository(dao: dao)
    let a = try folders.file("Aa.pdf")
    let b = try folders.file("BB.pdf", bytes: Data("%PDF-second".utf8))
    let original = try #require(try await first.import(url: a))
    try await first.awaitCoverWarmups()
    #expect(original.id == "document-74588244")
    #expect(buildItemId("BB.pdf", .PDF) == original.id)

    let cold = folders.repository(dao: dao)
    let other = try #require(try await cold.import(url: b))
    try await cold.awaitCoverWarmups()
    #expect(other.id != original.id)
    #expect(dao.getByItemId(original.id)?.documentUri == "Aa.pdf")
    var row = try #require(dao.getByItemId(other.id))
    #expect(row.documentUri == "BB.pdf")
    row.updatedAtEpochMillis = 123
    try await dao.insertOrReplace(entity: row)

    let restarted = folders.repository(dao: dao)
    let repeated = try #require(try await restarted.import(url: b))
    #expect(repeated.id == other.id)
    #expect(repeated.addedAtEpochMillis == 123)
    try await restarted.hydrate()
    try await restarted.awaitCoverWarmups()
    #expect(restarted.getImportedItems().map(\.id) == [original.id, other.id])
    #expect(try Data(contentsOf: #require(restarted.getDocumentUri(item: original))) == Data(contentsOf: a))
    #expect(try Data(contentsOf: #require(restarted.getDocumentUri(item: other))) == Data(contentsOf: b))
    #expect(try await restarted.removeById(itemId: original.id))

    let remaining = folders.repository(dao: dao)
    let again = try #require(try await remaining.import(url: b))
    try await remaining.awaitCoverWarmups()
    #expect(again.id == other.id)
    #expect(again.addedAtEpochMillis == 123)
    #expect(try await dao.getAll().count == 1)
  }

  @Test("Damaged rows stay reserved and reimport repairs them without blocking valid books")
  func damagedMetadata() async throws {
    let folders = try LocalTestFolders(), dao = RepositoryImportedComicArchiveDao()
    try await dao.insertOrReplace(entity: row("good"))
    var bad = try row(buildItemId("Aa.cbz", .CBZ), name: "Aa.cbz", format: .CBZ)
    bad.pageEntryNamesJson = "["
    try await dao.insertOrReplace(entity: bad)
    var invalid = try row("wrong-shape", name: "wrong.cbz", format: .CBZ)
    invalid.pageEntryNamesJson = "{}"
    try await dao.insertOrReplace(entity: invalid)
    let repo = folders.repository(dao: dao)
    try await repo.hydrate()
    try await repo.awaitCoverWarmups()
    #expect(repo.isHydratedFlow.value)
    #expect(repo.getImportedItems().map(\.id) == ["good"])
    #expect(repo.importedItemsFlow.value.map(\.id) == ["good"])
    let b = try await folders.zip("BB.cbz", entries: [("001.png", testPng)])
    let other = try #require(try await repo.import(url: b))
    #expect(other.id != bad.itemId)
    #expect(dao.getByItemId(bad.itemId)?.pageEntryNamesJson == "[")
    #expect(dao.getByItemId(invalid.itemId)?.pageEntryNamesJson == "{}")
    let a = try await folders.zip("Aa.cbz", entries: [("002.png", testWhitePng)])
    let repaired = try #require(try await repo.import(url: a))
    try await repo.awaitCoverWarmups()
    #expect(repaired.id == bad.itemId)
    #expect(repaired.addedAtEpochMillis == bad.updatedAtEpochMillis)
    let reopened = folders.repository(dao: dao)
    try await reopened.hydrate()
    try await reopened.awaitCoverWarmups()
    #expect(reopened.getImportedItems().count == 3)
    #expect(reopened.comicPages.getPages(item: repaired).map(\.id) == ["002.png"])
    #expect(reopened.comicPages.getPages(item: other).map(\.id) == ["001.png"])
  }
}
