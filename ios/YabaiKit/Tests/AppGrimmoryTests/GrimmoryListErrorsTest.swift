import CoreModel
import DataGrimmory
import FeatureLists
import Foundation
import Testing

@testable import AppGrimmory

/// Kotlin's Grimmory shelf adapters fail with `IllegalStateException`, so a list toast keeps the server's reason
/// ("Grimmory didn't save that: …"); only a transport failure reads "Couldn't reach Grimmory".
struct GrimmoryListErrorsTest {
  private let store = FakeGrimmoryCredentialStore(savedGrimmorySession())

  private func factory(_ failure: any Error) -> ClosureGrimmoryApiFactory {
    let api = FailingShelfApi(failure: failure)
    return .init { _ in api }
  }

  @Test func serverRefusalKeepsItsReasonForBothShelfKinds() async throws {
    let reason = "A shelf with this name already exists."
    let plain = GrimmoryShelfClientAdapter(
      grimmoryApiFactory: factory(GrimmoryError(reason)), grimmoryCredentialStore: store)
    let magic = GrimmoryMagicShelfClientAdapter(
      grimmoryApiFactory: factory(GrimmoryError(reason)), grimmoryCredentialStore: store)
    await #expect(throws: ListsError.illegalState(reason)) { try await plain.createShelf(name: "Akira") }
    await #expect(throws: ListsError.illegalState(reason)) { try await plain.deleteShelf(remoteId: "3") }
    await #expect(throws: ListsError.illegalState(reason)) { try await magic.deleteShelf(remoteId: "7") }
    do {
      _ = try await plain.createShelf(name: "Akira")
      Issue.record("Expected a refusal")
    } catch {
      #expect(
        shelfChangeFailedMessage(sourceName: "Grimmory", error: error)
          == "Grimmory didn't save that: \(reason)")
    }
  }

  @Test func missingMagicShelfOnRenameIsAStateError() async throws {
    let magic = GrimmoryMagicShelfClientAdapter(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in FailingShelfApi(failure: nil) },
      grimmoryCredentialStore: store)
    let shelf = RemoteShelf(remoteId: "9", name: "Gone", isOwned: true)
    await #expect(throws: ListsError.illegalState("Grimmory has no magic shelf “Gone” now.")) {
      try await magic.renameShelf(shelf: shelf, name: "New")
    }
  }

  @Test func writeWithoutSessionSaysNotConnected() async throws {
    let empty = FakeGrimmoryCredentialStore()
    let plain = GrimmoryShelfClientAdapter(
      grimmoryApiFactory: factory(GrimmoryError("unused")), grimmoryCredentialStore: empty)
    let magic = GrimmoryMagicShelfClientAdapter(
      grimmoryApiFactory: factory(GrimmoryError("unused")), grimmoryCredentialStore: empty)
    await #expect(throws: ListsError.illegalState("Grimmory is not connected.")) {
      try await plain.createShelf(name: "Akira")
    }
    await #expect(throws: ListsError.illegalState("Grimmory is not connected.")) {
      try await magic.deleteShelf(remoteId: "7")
    }
  }

  @Test func transportFailureIsLeftAlone() async throws {
    let plain = GrimmoryShelfClientAdapter(
      grimmoryApiFactory: factory(URLError(.notConnectedToInternet)), grimmoryCredentialStore: store)
    do {
      _ = try await plain.createShelf(name: "Akira")
      Issue.record("Expected a transport failure")
    } catch {
      #expect((error as? URLError)?.code == .notConnectedToInternet)
      #expect(
        shelfChangeFailedMessage(sourceName: "Grimmory", error: error)
          == "Couldn't reach Grimmory, so nothing changed.")
    }
  }
}

private final class FailingShelfApi: StubGrimmoryApi, GrimmoryShelvesApi, GrimmoryMagicShelvesApi {
  let failure: (any Error)?
  init(failure: (any Error)?) { self.failure = failure }
  var shelves: any GrimmoryShelvesApi { self }
  var magicShelves: any GrimmoryMagicShelvesApi { self }
  private func fail() throws -> Never { throw failure ?? GrimmoryError("Not used") }
  func getShelves(accessToken: String) async throws -> [GrimmoryShelf] { try fail() }
  func getShelfBookIds(accessToken: String, shelfId: String) async throws -> [String] { try fail() }
  func getCurrentUserId(accessToken: String) async throws -> String? { try fail() }
  func createShelf(accessToken: String, name: String) async throws -> GrimmoryShelf { try fail() }
  func renameShelf(accessToken: String, shelf: GrimmoryShelf, name: String) async throws
    -> GrimmoryShelf
  { try fail() }
  func deleteShelf(accessToken: String, shelfId: String) async throws { try fail() }
  func setBookShelves(
    accessToken: String, bookIds: [String], assignShelfIds: [String], unassignShelfIds: [String]
  ) async throws { try fail() }
  func getMagicShelves(accessToken: String) async throws -> [GrimmoryMagicShelfDto] {
    if let failure { throw failure }
    return []
  }
  func getMagicShelfBookIds(accessToken: String, shelfId: Int64) async throws -> [Int64] {
    try fail()
  }
  func saveMagicShelf(accessToken: String, shelf: GrimmoryMagicShelfDto) async throws
    -> GrimmoryMagicShelfDto
  { try fail() }
  func deleteMagicShelf(accessToken: String, shelfId: Int64) async throws { try fail() }
}
