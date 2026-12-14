import CoreCommon
import CoreModel
import Foundation
import Synchronization
import Testing

@testable import FeatureTranslation

private final class FakePreparer: TranslationModelPreparer {
  let pairs = Mutex<[(Locale.Language, Locale.Language)]>([])
  func prepare(source: Locale.Language, target: Locale.Language) async throws {
    pairs.withLock { $0.append((source, target)) }
  }
}
struct AddedLifecycleTests {
  @Test func addedAppleDownloadUsesPreparerAndEnglishIsANoOp() async throws {
    let preparer = FakePreparer()
    let subject = AppleTranslationEngine(preparer: preparer)
    try await subject.download(tag: "ru")
    try await subject.download(tag: "en")
    try await subject.delete(tag: "en")
    let pairs = preparer.pairs.withLock { $0 }
    #expect(pairs.count == 1)
    #expect(pairs.first.map { AppleTranslationEngine.tag(for: $0.0) } == "ru")
    #expect(pairs.first.map { AppleTranslationEngine.tag(for: $0.1) } == "en")
    await #expect(throws: TranslationEngineError.removalUnsupported) {
      try await subject.delete(tag: "ru")
    }
  }
  @Test func addedPreferencesStartNeverTouchesEngineAndStartIsConcurrentSafe() async throws {
    let setup = TestSetup()
    defer { setup.scope.cancel() }
    await withTaskGroup(of: Void.self) { group in
      for _ in 0..<20 { group.addTask { setup.service.startPreferences() } }
    }
    try await eventually { setup.service.state.value.preferencesLoaded }
    #expect(setup.engine.supportedReads == 0)
    #expect(!setup.service.state.value.ready)
    await withTaskGroup(of: Void.self) { group in
      for _ in 0..<20 { group.addTask { setup.service.start() } }
    }
    try await eventually { setup.service.state.value.ready }
    #expect(setup.engine.supportedReads == 1)
    #expect(setup.engine.downloadedReads == 1)
    #expect(setup.service.normalize("eng") == "en")
  }
  @Test func addedConcurrentDownloadDeduplicatesAndRetryClearsFailure() async throws {
    let setup = TestSetup()
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    try await waitPhase(setup.session, .NeedsDownload(["ru"]))
    await withTaskGroup(of: Void.self) { group in
      for _ in 0..<20 { group.addTask { setup.service.download(tag: "ru") } }
    }
    try await eventually { setup.engine.hasDownload("ru") }
    setup.engine.completeDownload("ru", failure: true)
    try await waitPhase(setup.session, .Failed(.Download))
    setup.session.retry()
    try await eventually { setup.engine.hasDownload("ru") }
    #expect(!setup.service.state.value.failed.contains("ru"))
    setup.engine.completeDownload("ru")
    try await waitPhase(
      setup.session,
      .Done(translation: "[ru] reluctant", sentence: "[ru] He was reluctant to leave."))
  }
  @Test func addedClosingCancelsInFlightHTTPAndKeepsCardClosed() async throws {
    let fixture = HTTPFixture { _ in
      var reply = StubReply()
      reply.hang = true
      return reply
    }
    let setup = TestSetup(
      engine: FakeEngine(["en", "ru"]),
      preferences: TranslationPreferences(targetLanguage: "ru", provider: .DeepL),
      client: DeepLClient(httpClient: fixture.session), keys: MemoryKeys("k"))
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    try await eventually { fixture.requests.count == 1 }
    setup.session.close()
    #expect(setup.session.current.value == nil)
    #expect(setup.engine.translated.isEmpty)
  }
  @Test func addedRemovingEnglishIsNoOpAndRemovingLanguageRefreshes() async throws {
    let setup = TestSetup(engine: FakeEngine(["en", "ru"]))
    defer { setup.scope.cancel() }
    setup.service.start()
    try await eventually { setup.service.state.value.ready }
    setup.service.remove(tag: "en")
    setup.service.remove(tag: "ru")
    try await eventually { setup.service.state.value.downloaded == ["en"] }
    #expect(setup.engine.deletes == ["ru"])
  }
  @Test func addedRememberingOtherLanguageAndManualSource() async throws {
    let setup = TestSetup(engine: FakeEngine(["en", "ru", "de"]))
    defer { setup.scope.cancel() }
    setup.service.start()
    try await eventually { setup.service.state.value.ready }
    setup.service.rememberPick(from: "ru", to: "de")
    try await eventually { setup.service.state.value.preferences.otherLanguage == "de" }
    #expect(setup.service.state.value.preferences.targetLanguage == "ru")
    setup.session.open(selection: word)
    _ = try await settled(setup.session)
    setup.session.pickFrom(tag: "ru")
    try await eventually {
      setup.session.current.value?.from == "ru" && setup.session.current.value?.to == "de"
    }
    setup.session.pickFrom(tag: nil)
    try await eventually {
      setup.session.current.value?.from == "en" && setup.session.current.value?.to == "ru"
    }
  }
}

private final class GatedEngine: TranslationEngine {
  let supportedGate = CurrentValueFlow(false)
  let downloadedGate = CurrentValueFlow(false)
  let calls = Mutex<[String]>([])
  func supportedLanguages() async -> Set<String> {
    calls.withLock { $0.append("supported") }
    do { for try await ready in supportedGate { if ready { break } } } catch {}
    return ["en", "ru"]
  }
  func downloadedLanguages() async throws -> Set<String> {
    calls.withLock { $0.append("downloaded") }
    for try await ready in downloadedGate { if ready { break } }
    try Task.checkCancellation()
    return ["en", "ru"]
  }
  func download(tag: String) async throws {}
  func delete(tag: String) async throws { throw TranslationEngineError.removalUnsupported }
  func translate(text: String, from: String, to: String) async throws -> String { text }
}
private final class SuspendedEngine: TranslationEngine {
  let pending = Mutex<CheckedContinuation<String, any Error>?>(nil)
  let didReturn = CurrentValueFlow(false)
  func supportedLanguages() async -> Set<String> { ["en", "ru"] }
  func downloadedLanguages() async throws -> Set<String> { ["en", "ru"] }
  func download(tag: String) async throws {}
  func delete(tag: String) async throws {}
  func translate(text: String, from: String, to: String) async throws -> String {
    if text == "old" {
      let answer: String = try await withCheckedThrowingContinuation { continuation in
        pending.withLock { $0 = continuation }
      }
      didReturn.set(true)
      return answer
    }
    return "new answer"
  }
  func complete() {
    let continuation = pending.withLock {
      let value = $0
      $0 = nil
      return value
    }
    continuation?.resume(returning: "old answer")
  }
}
extension AddedLifecycleTests {
  @Test func addedSupportedDiscoveryPrecedesDownloadedAndReadiness() async throws {
    let engine = GatedEngine()
    let scope = TaskScope()
    defer { scope.cancel() }
    let service = TranslationService(
      engine: engine, preferencesStore: MemoryPreferences(TranslationPreferences()), scope: scope)
    service.start()
    try await eventually { engine.calls.withLock { $0 == ["supported"] } }
    #expect(service.state.value.supported.isEmpty)
    #expect(!service.state.value.loaded && !service.state.value.ready)
    #expect(service.normalize("eng") == nil)
    engine.supportedGate.set(true)
    try await eventually { engine.calls.withLock { $0 == ["supported", "downloaded"] } }
    #expect(service.normalize("eng") == "en")
    #expect(!service.state.value.loaded && !service.state.value.ready)
    engine.downloadedGate.set(true)
    try await eventually { service.state.value.ready }
    service.remove(tag: "ru")
    try await eventually { engine.calls.withLock { $0.count == 3 } }
    #expect(service.state.value.downloaded == ["en", "ru"])
  }
  @Test func addedReplacedCollectorCannotPublishAnOldTranslation() async throws {
    let engine = SuspendedEngine()
    let scope = TaskScope()
    defer {
      scope.cancel()
      engine.complete()
    }
    let service = TranslationService(
      engine: engine,
      preferencesStore: MemoryPreferences(TranslationPreferences(targetLanguage: "ru")),
      scope: scope)
    let session = TranslationSession(service: service, scope: scope)
    session.open(selection: ReaderTextSelection(text: "old", bookLanguage: "en"))
    try await eventually { engine.pending.withLock { $0 != nil } }
    session.open(selection: ReaderTextSelection(text: "new", bookLanguage: "en"))
    try await waitPhase(session, .Done(translation: "new answer", sentence: nil))
    engine.complete()
    try await eventually { engine.didReturn.value }
    #expect(session.current.value?.phase == .Done(translation: "new answer", sentence: nil))
    session.close()
    #expect(session.current.value == nil)
  }
  @Test func addedRefreshUsageUpdatesAccountWithoutChangingProvider() async throws {
    let fixture = deepLFixture()
    let setup = TestSetup(
      preferences: TranslationPreferences(provider: .Device),
      client: DeepLClient(httpClient: fixture.session), keys: MemoryKeys("k:fx"))
    defer { setup.scope.cancel() }
    setup.service.startPreferences()
    try await eventually { setup.service.deepL?.state.value.loaded == true }
    let account = try #require(setup.service.deepL)
    account.refreshUsage()
    try await eventually { account.state.value.usage == DeepLUsage(used: 10, limit: 500000) }
    #expect(setup.preferences.flow.value.provider == .Device)
  }
}
