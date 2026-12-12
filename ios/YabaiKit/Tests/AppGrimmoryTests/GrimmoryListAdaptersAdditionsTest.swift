import CoreModel
import DataGrimmory
import FeatureLists
import Synchronization
import Testing

@testable import AppGrimmory

struct GrimmoryListAdaptersAdditionsTest {
  private let api = ShelfApi()
  private var factory: ClosureGrimmoryApiFactory { .init { [api] _ in api } }
  private let store = FakeGrimmoryCredentialStore(savedGrimmorySession())

  @Test func addedPlainShelfReadsPublicOwnershipAndAssignsOnlyGrimmoryBooks() async throws {
    let client = GrimmoryShelfClientAdapter(
      grimmoryApiFactory: factory, grimmoryCredentialStore: store)
    let shelves = try #require(try await client.fetchShelves())
    let entry = try single(shelves)
    #expect(
      entry.shelf
        == RemoteShelf(
          remoteId: "3", name: "Book club", icon: "books",
          iconType: "icon", isPublic: true, isOwned: false, sortField: "title", itemCount: 2))
    #expect(entry.itemIds == ["grimmory:item:42", "grimmory:item:5"])
    try await client.setOnShelf(
      remoteId: "3", itemIds: ["grimmory:item:42", "local:5", "grimmory:item:5"], onShelf: true)
    #expect(api.assignments.withLock { $0 } == [["42", "5"], ["3"], []])
  }

  @Test func addedMagicShelfResolvesNamesAndPreservesIconAndVisibilityOnWrite() async throws {
    let client = GrimmoryMagicShelfClientAdapter(
      grimmoryApiFactory: factory, grimmoryCredentialStore: store)
    #expect(client.kind == .ServerMagicShelf)
    let shelves = try #require(try await client.fetchShelves())
    let entry = try single(shelves)
    let rules = ListRules(rules: [.init(field: .Shelf, operator: .AnyOf, values: ["Book club"])])
    #expect(
      entry.shelf
        == RemoteShelf(
          remoteId: "7", name: "Magic", icon: "star", iconType: "icon",
          isPublic: true, isOwned: true, rules: rules.encode()))
    #expect(entry.itemIds == ["grimmory:item:5", "grimmory:item:42"])
    let updated = ListRules(rules: [.init(field: .Shelf, operator: .AnyOf, values: ["BOOK CLUB"])])
    let result = try await client.updateRuled(shelf: entry.shelf, name: "Updated", rules: updated)
    #expect(result.rules == updated.encode())
    let expected = try rules.toGrimmoryFilterJson { _ in "3" }
    #expect(
      api.saved.withLock { $0 }
        == GrimmoryMagicShelfDto(
          id: 7, name: "Updated", icon: "star",
          iconType: "icon", filterJson: expected, isPublic: true))
  }

  @Test func addedShelfReadWithoutSessionAndMagicWriteErrors() async throws {
    let empty = FakeGrimmoryCredentialStore()
    let plain = GrimmoryShelfClientAdapter(
      grimmoryApiFactory: factory, grimmoryCredentialStore: empty)
    let magic = GrimmoryMagicShelfClientAdapter(
      grimmoryApiFactory: factory, grimmoryCredentialStore: empty)
    #expect(try await plain.fetchShelves() == nil)
    #expect(try await magic.fetchShelves() == nil)
    do {
      _ = try await magic.createShelf(name: "New")
      Issue.record("Expected refusal")
    } catch {
      #expect((error as? GrimmoryError)?.errorDescription == "A magic shelf is made from rules.")
    }
    do {
      try await magic.setOnShelf(remoteId: "7", itemIds: [], onShelf: true)
      Issue.record("Expected refusal")
    } catch {
      #expect((error as? GrimmoryError)?.errorDescription == "A magic shelf picks its own books.")
    }
  }
}

private final class ShelfApi: StubGrimmoryApi, GrimmoryShelvesApi, GrimmoryMagicShelvesApi {
  var shelves: any GrimmoryShelvesApi { self }
  var magicShelves: any GrimmoryMagicShelvesApi { self }
  let assignments = Mutex<[[String]]>([])
  let saved = Mutex<GrimmoryMagicShelfDto?>(nil)
  func getShelves(accessToken: String) async throws -> [GrimmoryShelf] {
    #expect(accessToken == "saved-access-token")
    return [
      .init(
        id: "3", name: "Book club", icon: "books", iconType: "icon", sortField: "title",
        ownerUserId: "other", isPublic: true, bookCount: 2)
    ]
  }
  func getShelfBookIds(accessToken: String, shelfId: String) async throws -> [String] {
    #expect(shelfId == "3")
    return ["42", "5"]
  }
  func getCurrentUserId(accessToken: String) async throws -> String? { "me" }
  func createShelf(accessToken: String, name: String) async throws -> GrimmoryShelf {
    throw GrimmoryError("Not used")
  }
  func renameShelf(accessToken: String, shelf: GrimmoryShelf, name: String) async throws
    -> GrimmoryShelf
  { throw GrimmoryError("Not used") }
  func deleteShelf(accessToken: String, shelfId: String) async throws {
    throw GrimmoryError("Not used")
  }
  func setBookShelves(
    accessToken: String, bookIds: [String], assignShelfIds: [String], unassignShelfIds: [String]
  ) async throws {
    assignments.withLock { $0 = [bookIds, assignShelfIds, unassignShelfIds] }
  }
  func getMagicShelves(accessToken: String) async throws -> [GrimmoryMagicShelfDto] {
    let rules = ListRules(rules: [.init(field: .Shelf, operator: .AnyOf, values: ["Book club"])])
    let filter = try rules.toGrimmoryFilterJson { _ in "3" }
    return [
      .init(
        id: 7, name: "Magic", icon: "star", iconType: "icon", filterJson: filter, isPublic: true),
      .init(name: "Missing ID", filterJson: filter),
    ]
  }
  func getMagicShelfBookIds(accessToken: String, shelfId: Int64) async throws -> [Int64] {
    #expect(shelfId == 7)
    return [5, 42]
  }
  func saveMagicShelf(accessToken: String, shelf: GrimmoryMagicShelfDto) async throws
    -> GrimmoryMagicShelfDto
  {
    saved.withLock { $0 = shelf }
    return shelf
  }
  func deleteMagicShelf(accessToken: String, shelfId: Int64) async throws {
    throw GrimmoryError("Not used")
  }
}
