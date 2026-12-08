import Foundation
import Testing

@testable import FeatureTranslation

struct DeepLTranslationTest {
  @Test("with DeepL picked, a language not on the tablet needs no download")
  func withDeepLPickedALanguageNotOnTheTabletNeedsNoDownload() async throws {
    let http = deepLFixture()
    let setup = makeSetup(http)
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    #expect(
      try await settled(setup.session)
        == .Done(translation: "deepl:word", sentence: "deepl:sentence", by: .DeepL))
  }
  @Test("DeepL offline falls back to the tablet and says why")
  func deepLOfflineFallsBackToTheTabletAndSaysWhy() async throws {
    let http = deepLFixture(offline: true)
    let setup = makeSetup(http, onTablet: ["en", "ru"])
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    #expect(
      try await settled(setup.session)
        == .Done(
          translation: "tablet:reluctant", sentence: "tablet:He was reluctant to leave.",
          by: .Device, fallback: .Unreachable))
  }
  @Test("DeepL failing with nothing on the tablet to fall back on fails the card")
  func deepLFailingWithNothingOnTheTabletToFallBackOnFailsTheCard() async throws {
    let http = deepLFixture(status: 456)
    let setup = makeSetup(http)
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    #expect(try await settled(setup.session) == .Failed(.DeepL))
  }
  @Test("a language DeepL lacks goes to the tablet, which asks for its download first")
  func aLanguageDeepLLacksGoesToTheTabletWhichAsksForItsDownloadFirst() async throws {
    let http = deepLFixture()
    let setup = makeSetup(http)
    defer { setup.scope.cancel() }
    setup.session.open(selection: word.copy { $0.bookLanguage = "he" })
    try await waitPhase(setup.session, .NeedsDownload(["he", "ru"]))
  }
  @Test("switching to the tablet in the chip translates again there")
  func switchingToTheTabletInTheChipTranslatesAgainThere() async throws {
    let http = deepLFixture()
    let setup = makeSetup(http, onTablet: ["en", "ru"])
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    _ = try await settled(setup.session)
    setup.service.updatePreferences { $0.copy { $0.provider = .Device } }
    let phase = try await settled(setup.session, by: .Device)
    #expect(
      phase == .Done(translation: "tablet:reluctant", sentence: "tablet:He was reluctant to leave.")
    )
  }
  @Test("DeepL picked without a key is the tablet") func deepLPickedWithoutAKeyIsTheTablet()
    async throws
  {
    let http = deepLFixture()
    let setup = makeSetup(http, key: nil)
    defer { setup.scope.cancel() }
    setup.service.start()
    try await eventually { setup.service.state.value.ready }
    #expect(setup.service.state.value.provider == .Device)
    #expect(!setup.service.state.value.usesDeepL(from: "en", to: "ru"))
  }
  @Test("a key that works is saved and picks DeepL") func aKeyThatWorksIsSavedAndPicksDeepL()
    async throws
  {
    let http = deepLFixture()
    let keys = MemoryKeys(nil)
    let setup = makeSetup(http, provider: .Device, keys: keys)
    defer { setup.scope.cancel() }
    setup.service.start()
    try await eventually { setup.service.state.value.ready }
    let account = try #require(setup.service.deepL)
    #expect(try await account.saveKey("  newkey:fx ") == nil)
    #expect(keys.flow.value == "newkey:fx")
    #expect(setup.preferences.flow.value.provider == .DeepL)
    let state = account.state.value
    #expect(state.hasKey && state.isFree)
    #expect(state.keyHint == "••••wkey:fx")
    #expect(state.usage == DeepLUsage(used: 10, limit: 500_000))
  }
  @Test("a refused key isn't saved") func aRefusedKeyIsntSaved() async throws {
    let http = deepLFixture(status: 403)
    let keys = MemoryKeys(nil)
    let setup = makeSetup(http, provider: .Device, keys: keys)
    defer { setup.scope.cancel() }
    setup.service.start()
    try await eventually { setup.service.state.value.ready }
    let account = try #require(setup.service.deepL)
    #expect(try await account.saveKey("bad") == .KeyRefused)
    #expect(keys.flow.value == nil)
    #expect(setup.preferences.flow.value.provider == .Device)
  }
  @Test("removing the key goes back to the tablet") func removingTheKeyGoesBackToTheTablet()
    async throws
  {
    let http = deepLFixture()
    let keys = MemoryKeys("k:fx")
    let setup = makeSetup(http, keys: keys)
    defer { setup.scope.cancel() }
    setup.service.start()
    try await eventually { setup.service.state.value.ready }
    let account = try #require(setup.service.deepL)
    account.removeKey()
    try await eventually {
      keys.flow.value == nil && !setup.service.state.value.deepL.hasKey
        && setup.preferences.flow.value.provider == .Device
    }
  }
  @Test("a card waits for the saved DeepL key instead of asking the tablet")
  func aCardWaitsForTheSavedDeepLKeyInsteadOfAskingTheTablet() async throws {
    let http = deepLFixture()
    let keys = SlowKeys()
    let setup = makeSetup(http, onTablet: ["en", "ru"], keys: keys)
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    try await eventually { setup.service.state.value.loaded }
    #expect(setup.session.current.value == nil)
    keys.read("k:fx")
    #expect(
      try await settled(setup.session)
        == .Done(translation: "deepl:word", sentence: "deepl:sentence", by: .DeepL))
    #expect(setup.engine.translated.isEmpty)
  }
  private func makeSetup(
    _ http: HTTPFixture, onTablet: Set<String> = ["en"], provider: TranslationProvider = .DeepL,
    key: String? = "k:fx", keys: (any DeepLKeyStore)? = nil
  ) -> TestSetup {
    TestSetup(
      engine: FakeEngine(onTablet, tabletPrefix: true),
      preferences: TranslationPreferences(targetLanguage: "ru", provider: provider),
      client: DeepLClient(httpClient: http.session), keys: keys ?? MemoryKeys(key))
  }
}
