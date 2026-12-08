import CoreCommon
import CoreModel
import Foundation
import Synchronization
import Testing

@testable import FeatureTranslation

func eventually(
  _ predicate: @escaping @Sendable () -> Bool, sourceLocation: SourceLocation = #_sourceLocation
) async throws {
  let deadline = ContinuousClock.now.advanced(by: .seconds(5))
  while !predicate() {
    if ContinuousClock.now >= deadline {
      Issue.record("Condition did not become true", sourceLocation: sourceLocation)
      throw TestError("timeout")
    }
    try await Task.sleep(for: .milliseconds(1))
  }
}
final class MemoryPreferences: TranslationPreferencesStore {
  let flow: CurrentValueFlow<TranslationPreferences>
  init(_ value: TranslationPreferences) { flow = CurrentValueFlow(value) }
  var preferences: ModelFlow<TranslationPreferences> { flow.flow }
  func update(_ transform: @escaping @Sendable (TranslationPreferences) -> TranslationPreferences)
    async throws
  { flow.update { $0 = transform($0) } }
}
final class MemoryKeys: DeepLKeyStore {
  let flow: CurrentValueFlow<String?>
  init(_ value: String?) { flow = CurrentValueFlow(value) }
  var key: ModelFlow<String?> { flow.flow }
  func save(key: String) async throws { flow.set(key) }
  func clear() async throws { flow.set(nil) }
}
final class SlowKeys: DeepLKeyStore {
  private struct State {
    var saved: String?? = nil
    var observers: [AsyncThrowingStream<String?, any Error>.Continuation] = []
  }
  private let state = Mutex(State())
  var key: ModelFlow<String?> {
    ModelFlow { [self] in
      AsyncThrowingStream { continuation in
        let saved = state.withLock {
          $0.observers.append(continuation)
          return $0.saved
        }
        if let saved { continuation.yield(saved) }
      }
    }
  }
  func read(_ saved: String?) {
    let observers = state.withLock {
      $0.saved = .some(saved)
      return $0.observers
    }
    for observer in observers { observer.yield(saved) }
  }
  func save(key: String) async throws {}
  func clear() async throws {}
}
final class FakeEngine: TranslationEngine {
  private struct State {
    var onTablet: Set<String>
    var translated: [String] = []
    var downloads: [String: CheckedContinuation<Void, any Error>] = [:]
    var supportedReads = 0
    var downloadedReads = 0
    var deletes: [String] = []
  }
  private let state: Mutex<State>
  let tabletPrefix: Bool
  init(_ onTablet: Set<String> = ["en"], tabletPrefix: Bool = false) {
    state = Mutex(State(onTablet: onTablet))
    self.tabletPrefix = tabletPrefix
  }
  var translated: [String] { state.withLock { $0.translated } }
  var supportedReads: Int { state.withLock { $0.supportedReads } }
  var downloadedReads: Int { state.withLock { $0.downloadedReads } }
  var deletes: [String] { state.withLock { $0.deletes } }
  func supportedLanguages() async -> Set<String> {
    state.withLock { $0.supportedReads += 1 }
    return ["en", "ru", "de", "he"]
  }
  func downloadedLanguages() async throws -> Set<String> {
    state.withLock {
      $0.downloadedReads += 1
      return $0.onTablet
    }
  }
  func download(tag: String) async throws {
    try await withCheckedThrowingContinuation { continuation in
      state.withLock { $0.downloads[tag] = continuation }
    }
    _ = state.withLock { $0.onTablet.insert(tag) }
  }
  func hasDownload(_ tag: String) -> Bool { state.withLock { $0.downloads[tag] != nil } }
  func completeDownload(_ tag: String, failure: Bool = false) {
    let continuation = state.withLock { $0.downloads.removeValue(forKey: tag) }
    if failure {
      continuation?.resume(throwing: TestError("offline"))
    } else {
      continuation?.resume()
    }
  }
  func delete(tag: String) async throws {
    state.withLock {
      $0.onTablet.remove(tag)
      $0.deletes.append(tag)
    }
  }
  func translate(text: String, from: String, to: String) async throws -> String {
    state.withLock { $0.translated.append(text) }
    return tabletPrefix ? "tablet:\(text)" : "[\(to)] \(text)"
  }
}
let word = ReaderTextSelection(
  text: "reluctant", before: "He was ", after: " to leave.", bookLanguage: "en-US")
struct TestSetup: Sendable {
  let scope: TaskScope
  let engine: FakeEngine
  let preferences: MemoryPreferences
  let service: TranslationService
  let session: FeatureTranslation.TranslationSession
  init(
    engine: FakeEngine = FakeEngine(),
    preferences: TranslationPreferences = TranslationPreferences(targetLanguage: "ru"),
    client: DeepLClient? = nil, keys: (any DeepLKeyStore)? = nil
  ) {
    scope = TaskScope()
    self.engine = engine
    self.preferences = MemoryPreferences(preferences)
    service = TranslationService(
      engine: engine, preferencesStore: self.preferences, scope: scope, deepLClient: client,
      deepLKeyStore: keys, deviceLocale: { Locale(identifier: "en") })
    session = TranslationSession(service: service, scope: scope)
  }
}
func waitPhase(_ session: FeatureTranslation.TranslationSession, _ expected: TranslationPhase)
  async throws
{
  try await eventually { session.current.value?.phase == expected }
}
func settled(
  _ session: FeatureTranslation.TranslationSession, by provider: TranslationProvider? = nil
) async throws -> TranslationPhase {
  try await eventually {
    guard let phase = session.current.value?.phase else { return false }
    if let provider {
      if case .Done(_, _, let by, _) = phase { return provider == by }
      return false
    }
    return phase != .Translating
  }
  return try #require(session.current.value?.phase)
}
func deepLFixture(status: Int = 200, offline: Bool = false) -> HTTPFixture {
  HTTPFixture { request in
    if offline { throw URLError(.notConnectedToInternet) }
    let body =
      request.url?.path.hasSuffix("usage") == true
      ? #"{"character_count":10,"character_limit":500000}"#
      : #"{"translations":[{"text":"deepl:word"},{"text":"deepl:sentence"}]}"#
    return StubReply(body, status: status)
  }
}
func assertFailure(
  _ expected: DeepLFailure, sourceLocation: SourceLocation = #_sourceLocation,
  _ block: () async throws -> Void
) async throws {
  do {
    try await block()
    Issue.record("Expected \(expected)", sourceLocation: sourceLocation)
  } catch let error as DeepLException {
    #expect(error.failure == expected, sourceLocation: sourceLocation)
  }
}
