import CoreModel
import Foundation
import Testing
@testable import FeatureLibrary

private actor DescriptionManualClock {
  struct Waiter { let deadline: Int64; let continuation: CheckedContinuation<Void, any Error> }
  var now: Int64 = 0
  var pending: [UUID: Waiter] = [:]
  var cancelled = Set<UUID>()
  var count: Int { pending.count }
  func sleep(_ milliseconds: Int64) async throws {
    try Task.checkCancellation()
    let id = UUID()
    try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
        if cancelled.remove(id) != nil { continuation.resume(throwing: CancellationError()) }
        else { pending[id] = .init(deadline: now + milliseconds, continuation: continuation) }
      }
    } onCancel: { Task { await self.cancel(id) } }
  }
  private func cancel(_ id: UUID) {
    if let waiter = pending.removeValue(forKey: id) { waiter.continuation.resume(throwing: CancellationError()) }
    else { cancelled.insert(id) }
  }
  func advance(to next: Int64) {
    now = next
    for id in pending.keys.filter({ (pending[$0]?.deadline ?? Int64.max) <= now }) {
      pending.removeValue(forKey: id)?.continuation.resume()
    }
  }
}
private struct DescriptionLoaderFake: LibraryBookDescriptionLoader {
  let clock: DescriptionManualClock
  let result: String?
  func description(_ item: ReadableItem) async throws -> String? { try await clock.sleep(300); return result }
}
@MainActor struct LibraryBookDescriptionOwnerAddedTests {
  @Test func added_placeholder_waits_150ms_then_full_description_arrives() async throws {
    let book = slice56Book().copy { $0.description = nil }
    let owner = LibraryBookDescriptionOwner(item: book)
    let clock = DescriptionManualClock()
    let task = Task { try await owner.load(item: book, loader: DescriptionLoaderFake(clock: clock, result: "Whole description"), sleep: { try await clock.sleep($0) }) }
    for _ in 0..<1000 { if await clock.count == 2 { break }; await Task.yield() }
    #expect(await clock.count == 2)
    await clock.advance(to: 149); #expect(!owner.loading && owner.text == nil)
    await clock.advance(to: 150)
    for _ in 0..<1000 where !owner.loading { await Task.yield() }
    #expect(owner.loading)
    await clock.advance(to: 300); try await task.value
    #expect(!owner.loading && owner.text == "Whole description")
  }
  @Test func added_existing_description_never_flickers_and_nil_loader_result_falls_back() async throws {
    let book = slice56Book(); let clock = DescriptionManualClock()
    let owner = LibraryBookDescriptionOwner(item: book)
    #expect(owner.text == book.description)
    let task = Task { try await owner.load(item: book, loader: DescriptionLoaderFake(clock: clock, result: nil), sleep: { try await clock.sleep($0) }) }
    for _ in 0..<1000 { if await clock.count == 2 { break }; await Task.yield() }
    await clock.advance(to: 150)
    for _ in 0..<20 { await Task.yield() }
    #expect(!owner.loading && owner.text == book.description)
    await clock.advance(to: 300); try await task.value
    #expect(!owner.loading && owner.text == book.description)
    let updated = book.copy { $0.description = "Updated catalog description" }
    owner.updateCatalog(item: updated)
    #expect(owner.text == updated.description)
  }
  @Test func added_description_cancellation_and_changed_book_do_not_publish_old_result() async throws {
    let book = slice56Book(); let other = slice56Book("other").copy { $0.description = "Other description" }
    let clock = DescriptionManualClock(); let owner = LibraryBookDescriptionOwner(item: book)
    let task = Task { try await owner.load(item: book, loader: DescriptionLoaderFake(clock: clock, result: "Stale"), sleep: { try await clock.sleep($0) }) }
    for _ in 0..<1000 { if await clock.count == 2 { break }; await Task.yield() }
    owner.reset(item: other); task.cancel()
    do { try await task.value; Issue.record("Expected cancellation") } catch is CancellationError {} catch { throw error }
    #expect(owner.text == other.description && !owner.loading)
    #expect(await clock.count == 0)
  }
}
