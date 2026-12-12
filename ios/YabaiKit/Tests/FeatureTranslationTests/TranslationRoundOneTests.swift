import Foundation
import SwiftUI
import Synchronization
import Testing

@testable import CoreCommon
@testable import FeatureTranslation

private struct PromptEngine: TranslationEngine {
  let apple: AppleTranslationEngine
  func supportedLanguages() async -> Set<String> { ["en", "fr"] }
  func downloadedLanguages() async throws -> Set<String> { ["en"] }
  func download(tag: String) async throws { try await apple.download(tag: tag) }
  func delete(tag: String) async throws { throw TestError("unexpected delete") }
  func translate(text: String, from: String, to: String) async throws -> String {
    throw TestError("unexpected translation")
  }
}

private final class SleepingPrompt: TranslationPreparationSession, Sendable {
  let started = Mutex(false)
  func prepareTranslation() async throws {
    started.withLock { $0 = true }
    try await Task.sleep(for: .seconds(30))
  }
}

@MainActor struct TranslationRoundOneTests {
  @Test func losingPromptTaskWithoutCancellingDownload() async throws {
    let presenter = SwiftUITranslationModelPreparer()
    presenter.attach()
    let scope = TaskScope()
    defer {
      presenter.detach()
      scope.cancel()
    }
    let service = TranslationService(
      engine: PromptEngine(apple: .init(preparer: presenter)),
      preferencesStore: MemoryPreferences(.init(targetLanguage: "fr")), scope: scope)
    let session = FeatureTranslation.TranslationSession(service: service, scope: scope)
    session.open(selection: word)
    try await waitPhase(session, .NeedsDownload(["fr"]))
    try await eventually { scope.trackedTaskCount == 2 }
    session.download()
    try await waitPhase(session, .Downloading(["fr"]))
    try await waitForScreen { presenter.current != nil }
    let id = try #require(presenter.current?.id)
    let prompt = SleepingPrompt()
    let task = Task { await presenter.run(id, session: prompt) }
    defer { task.cancel() }
    try await eventually { prompt.started.withLock { $0 } }
    task.cancel()
    await task.value
    presenter.detach()
    presenter.attach()
    try await eventually { scope.trackedTaskCount == 2 }
    #expect(service.state.value.failed == ["fr"])
    #expect(service.state.value.downloading.isEmpty)
    try await waitPhase(session, .Failed(.Download))
    session.close()
    session.open(selection: word)
    #expect(session.current.value?.phase == .Failed(.Download))
    let owner = ReaderTranslationOverlayState(session: session, service: service)
    #expect(owner.panel?.phase == .failed(TranslationCopy.DownloadFailed))
    owner.session.retry()
    try await waitForScreen { presenter.current != nil }
    #expect(presenter.current?.id != id)
    #expect(service.state.value.failed.isEmpty)
  }

  @Test func callerCancelledBeforeDetach() async throws {
    let presenter = SwiftUITranslationModelPreparer()
    presenter.attach()
    let engine = AppleTranslationEngine(preparer: presenter)
    let first = Task { try await engine.download(tag: "fr") }
    try await waitForScreen { presenter.current != nil }
    let second = Task { try await engine.download(tag: "de") }
    try await waitForScreen { presenter.waiting.count == 1 }
    first.cancel()
    second.cancel()
    presenter.detach()
    await #expect(throws: CancellationError.self) { try await first.value }
    await #expect(throws: CancellationError.self) { try await second.value }
    #expect(presenter.current == nil && presenter.waiting.isEmpty)
  }

  @Test func successfulValidationFailedWrite() async throws {
    for status in [200, 403] {
      let http = deepLFixture(status: status)
      let storage = SecretStorage()
      storage.state.withLock { $0.failWrite = true }
      let setup = TestSetup(
        client: .init(httpClient: http.session), keys: SecureDeepLKeyStore(storage: storage))
      defer { setup.scope.cancel() }
      let account = try #require(setup.service.deepL)
      let dialog = DeepLKeyDialogState(account: account, hasKey: false)
      dialog.edit("example:fx")
      dialog.beginCheck()
      await dialog.save { Issue.record("Unexpected dismissal") }
      #expect(http.requests.count == 1)
      #expect(storage.state.withLock { $0.accounts.count } == (status == 200 ? 1 : 0))
      #expect(!account.state.value.hasKey && !dialog.checking && dialog.canSave)
      if status == 200 {
        #expect(dialog.problem == .storage)
        #expect(dialog.supporting == "Couldn't keep the key on this iPhone. Try again.")
      } else {
        #expect(
          dialog.supporting
            == "DeepL didn't accept this key. Copy it again from your DeepL account.")
      }
      dialog.edit("another")
      #expect(dialog.supporting == TranslationCopy.DeepLKeyWhere)
    }
  }

  @Test func externalLanguageRemovalWhileAway() async throws {
    let setup = TestSetup(engine: FakeEngine(["en", "de"]))
    defer { setup.scope.cancel() }
    let first = TranslationSettingsState(service: setup.service)
    let task = Task { await first.observe() }
    try await waitForScreen { first.languages.count == 2 }
    task.cancel()
    await task.value
    try await setup.engine.delete(tag: "de")
    let settings = TranslationSettingsState(service: setup.service)
    let observation = Task { await settings.observe() }
    defer { observation.cancel() }
    settings.menu.show(.add)
    try await waitForScreen { settings.languages.count == 1 }
    #expect(settings.languages.map { $0.language.tag } == ["en"])
    #expect(settings.menu.available.contains { $0.tag == "de" })
    #expect(
      translationHubSummary(state: setup.service.state.value).hasSuffix("1 language on this iPhone")
    )
    settings.add("de")
    try await waitForScreen { setup.engine.hasDownload("de") }
    #expect(setup.engine.hasDownload("de"))
    setup.engine.completeDownload("de")
    try await eventually { setup.service.state.value.downloaded.contains("de") }
    observation.cancel()
    await observation.value

    #if os(macOS)
      let reads = setup.engine.downloadedReads
      let content = TranslationSettingsContent(service: setup.service)
      let host = NSHostingView(rootView: content.environment(\.scenePhase, .background))
      host.frame = CGRect(x: 0, y: 0, width: 393, height: 700)
      host.layoutSubtreeIfNeeded()
      try await eventually { setup.engine.downloadedReads > reads }
      try await setup.engine.delete(tag: "de")
      host.rootView = content.environment(\.scenePhase, .active)
      host.layoutSubtreeIfNeeded()
      try await eventually { setup.service.state.value.downloaded == ["en"] }

      let reader = TestSetup(engine: FakeEngine(["en", "de"]))
      defer { reader.scope.cancel() }
      reader.service.start()
      try await eventually { reader.service.state.value.downloaded.contains("de") }
      try await reader.engine.delete(tag: "de")
      let overlay = NSHostingView(
        rootView: ReaderTranslationOverlay(session: reader.session, service: reader.service))
      overlay.frame = host.frame
      overlay.layoutSubtreeIfNeeded()
      try await eventually { reader.service.state.value.downloaded == ["en"] }
    #endif
  }

  @Test func bookLanguageKeepsFromSearch() async throws {
    let setup = TestSetup(engine: FakeEngine(["en", "de", "ru"]))
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    _ = try await settled(setup.session)
    setup.session.pickFrom(tag: "de")
    let owner = ReaderTranslationOverlayState(session: setup.session, service: setup.service)
    let menu = owner.menu
    menu.show(.from)
    let query = String(TranslationLanguages.displayName("de").prefix(3))
    menu.filter(query)
    #expect(menu.installed.map(\.tag) == ["de"])
    menu.pick(nil, onPick: owner.pickFrom)
    #expect(menu.open == nil && setup.session.current.value?.from == "en")
    menu.show(.from)
    #expect(menu.query == query)
    #expect(menu.installed.map(\.tag) == ["de"])
    menu.pick(nil, onPick: owner.pickFrom)
    menu.show(.into)
    #expect(menu.query.isEmpty)
    menu.show(nil)
    menu.show(.from)
    #expect(menu.query == query)
    menu.pick("de", onPick: owner.pickFrom)
    menu.show(.from)
    #expect(menu.query.isEmpty)
    menu.filter(query)
    menu.show(nil)
    menu.show(.from)
    #expect(menu.query.isEmpty)
  }

  #if os(macOS)
    @Test func replacedPreparerAfterUnmount() async throws {
      let a = SwiftUITranslationModelPreparer()
      let b = SwiftUITranslationModelPreparer()
      defer {
        a.detach()
        b.detach()
      }
      func root(_ presenter: SwiftUITranslationModelPreparer?) -> some View {
        ZStack {
          if let presenter { Color.clear.translationModelPreparer(presenter) }
        }
      }
      let host = NSHostingView(rootView: root(a))
      host.frame = CGRect(x: 0, y: 0, width: 393, height: 700)
      host.layoutSubtreeIfNeeded()
      func request(_ presenter: SwiftUITranslationModelPreparer) -> Task<Void, any Error> {
        Task.immediate { @MainActor in
          try await presenter.prepare(
            source: .init(identifier: "fr"), target: .init(identifier: "en"))
        }
      }
      let pending = request(a)
      #expect(a.current != nil)
      host.rootView = root(b)
      host.layoutSubtreeIfNeeded()
      #expect(a.current == nil)
      if a.current != nil { pending.cancel() }
      await #expect(throws: TranslationPreparationError.noHost) { try await pending.value }
      let stale = request(a)
      #expect(a.current == nil)
      if a.current != nil { stale.cancel() }
      await #expect(throws: TranslationPreparationError.noHost) { try await stale.value }
      let replacement = request(b)
      #expect(b.current != nil)
      host.rootView = root(nil)
      host.layoutSubtreeIfNeeded()
      #expect(b.current == nil)
      if b.current != nil { replacement.cancel() }
      await #expect(throws: TranslationPreparationError.noHost) { try await replacement.value }
      for presenter in [a, b] {
        let orphan = request(presenter)
        #expect(presenter.current == nil && presenter.waiting.isEmpty)
        if presenter.current != nil { orphan.cancel() }
        await #expect(throws: TranslationPreparationError.noHost) { try await orphan.value }
      }
    }

    @Test func changingInjectedServiceInPlace() async throws {
      let httpA = deepLFixture()
      let httpB = deepLFixture()
      let keysA = MemoryKeys(nil)
      let keysB = MemoryKeys(nil)
      var a: TestSetup? = TestSetup(client: .init(httpClient: httpA.session), keys: keysA)
      weak let oldSession = a?.session
      weak let oldService = a?.service
      let b = TestSetup(client: .init(httpClient: httpB.session), keys: keysB)
      defer { b.scope.cancel() }
      func root(_ setup: TestSetup) -> some View {
        ZStack {
          TranslationSettingsContent(service: setup.service)
          ReaderTranslationOverlay(session: setup.session, service: setup.service)
        }
      }
      let host = NSHostingView(rootView: root(try #require(a)))
      host.frame = CGRect(x: 0, y: 0, width: 393, height: 700)
      host.layoutSubtreeIfNeeded()
      try await waitForScreen { oldService?.state.value.ready == true }
      host.rootView = root(b)
      host.layoutSubtreeIfNeeded()
      let oldScope = try #require(a?.scope)
      defer { oldScope.cancel() }
      a = nil
      try await waitForScreen {
        host.layoutSubtreeIfNeeded()
        return b.service.state.value.ready && oldSession == nil
      }
      #expect(b.engine.supportedReads == 1)
      #expect(b.service.state.value.ready)
      #expect(oldSession == nil)
      // Only the mounted settings collector should request usage on a new key.
      try await keysA.save(key: "a")
      try await waitForScreen { oldService?.state.value.deepL.hasKey == true }
      try await keysB.save(key: "b")
      try await waitForScreen { b.service.state.value.deepL.usage != nil }
      #expect(httpA.requests.isEmpty && httpB.requests.count == 1)
      // Drop the service's own preferences collector. Neither mounted view should retain A.
      oldScope.cancel()
      try await waitForScreen { oldService == nil }
      #expect(oldService == nil)
    }
  #endif
}
