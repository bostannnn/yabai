import Foundation
import Testing

@testable import FeatureTranslation

private actor DelayedPrompt: TranslationPreparationSession {
  private var pending: CheckedContinuation<Void, Never>?
  var running: Bool { pending != nil }
  func prepareTranslation() async throws {
    await withCheckedContinuation { pending = $0 }
  }
  func finish() {
    pending?.resume()
    pending = nil
  }
}

private enum FakeError: Error { case refused }
private struct FakePrompt: TranslationPreparationSession, Sendable {
  var failure = false
  func prepareTranslation() async throws {
    if failure { throw FakeError.refused }
  }
}

@MainActor
func waitForScreen(_ condition: () -> Bool) async throws {
  let deadline = ContinuousClock.now.advanced(by: .seconds(5))
  while !condition() {
    guard ContinuousClock.now < deadline else { throw TestError("screen timeout") }
    try await Task.sleep(for: .milliseconds(1))
  }
}

@MainActor struct TranslationPreparerAddedTests {
  let presenter = SwiftUITranslationModelPreparer()
  let source = Locale.Language(identifier: "fr")
  let target = Locale.Language(identifier: "en")

  private func request() -> Task<Void, any Error> {
    Task { try await presenter.prepare(source: source, target: target) }
  }

  @Test func addedNoAttachedHostFailsImmediately() async {
    await #expect(throws: TranslationPreparationError.noHost) {
      try await presenter.prepare(source: source, target: target)
    }
    #expect(presenter.current == nil)
  }

  @Test func addedSamePairWaitsThenReceivesItsOwnError() async throws {
    presenter.attach()
    defer { presenter.detach() }
    let first = request()
    try await waitForScreen { presenter.current != nil }
    let active = try #require(presenter.current)
    #expect(active.configuration.source == source && active.configuration.target == target)
    let second = request()
    try await waitForScreen { presenter.waiting.count == 1 }
    #expect(presenter.current?.id == active.id)
    await presenter.run(active.id, session: FakePrompt())
    try await first.value
    let next = try #require(presenter.current?.id)
    #expect(next != active.id && presenter.waiting.isEmpty)
    await presenter.run(active.id, session: FakePrompt())
    #expect(presenter.current?.id == next)
    await presenter.run(next, session: FakePrompt(failure: true))
    await #expect(throws: FakeError.refused) { try await second.value }
    #expect(presenter.current == nil)
  }

  @Test func addedQueuedAndActiveCancellationClearOnlyTheirOwnRequests() async throws {
    presenter.attach()
    defer { presenter.detach() }
    let first = request()
    try await waitForScreen { presenter.current != nil }
    let second = request()
    try await waitForScreen { !presenter.waiting.isEmpty }
    second.cancel()
    await #expect(throws: CancellationError.self) { try await second.value }
    #expect(presenter.waiting.isEmpty && presenter.current != nil)
    first.cancel()
    await #expect(throws: CancellationError.self) { try await first.value }
    #expect(presenter.current == nil)
  }

  @Test func addedLatePromptCannotFinishNextRequestAfterCancellation() async throws {
    presenter.attach()
    defer { presenter.detach() }
    let first = request()
    try await waitForScreen { presenter.current != nil }
    let id = try #require(presenter.current?.id)
    let prompt = DelayedPrompt()
    let run = Task { await presenter.run(id, session: prompt) }
    let deadline = ContinuousClock.now.advanced(by: .seconds(5))
    while !(await prompt.running) {
      guard ContinuousClock.now < deadline else { throw TestError("prompt did not start") }
      await Task.yield()
    }
    let second = request()
    try await waitForScreen { presenter.waiting.count == 1 }
    first.cancel()
    await #expect(throws: CancellationError.self) { try await first.value }
    let next = try #require(presenter.current?.id)
    await prompt.finish()
    await run.value
    #expect(presenter.current?.id == next && next != id)
    await presenter.run(next, session: FakePrompt())
    try await second.value
  }

  @Test func addedDisappearingHostReleasesBothWaiters() async throws {
    presenter.attach()
    let first = request()
    let second = request()
    try await waitForScreen { presenter.waiting.count == 1 }
    presenter.detach()
    for task in [first, second] {
      await #expect(throws: TranslationPreparationError.noHost) { try await task.value }
    }
    #expect(presenter.waiting.isEmpty && presenter.current == nil)
  }
}
