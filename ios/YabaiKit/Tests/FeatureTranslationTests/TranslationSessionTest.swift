import Testing

@testable import FeatureTranslation

struct TranslationSessionTest {
  @Test("a word waits for its language, then translates with its sentence")
  func aWordWaitsForItsLanguageThenTranslatesWithItsSentence() async throws {
    let setup = TestSetup()
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    try await waitPhase(setup.session, .NeedsDownload(["ru"]))
    setup.session.download()
    try await waitPhase(setup.session, .Downloading(["ru"]))
    try await eventually { setup.engine.hasDownload("ru") }
    setup.engine.completeDownload("ru")
    try await waitPhase(
      setup.session,
      .Done(translation: "[ru] reluctant", sentence: "[ru] He was reluctant to leave."))
    #expect(setup.service.state.value.downloaded.contains("ru"))
  }
  @Test("swap turns the pair round") func swapTurnsThePairRound() async throws {
    let setup = TestSetup(engine: FakeEngine(["en", "ru"]))
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    _ = try await settled(setup.session)
    setup.session.swap()
    try await eventually {
      setup.session.current.value?.from == "ru" && setup.session.current.value?.to == "en"
    }
  }
  @Test("picking another To translates again and is remembered")
  func pickingAnotherToTranslatesAgainAndIsRemembered() async throws {
    let setup = TestSetup(engine: FakeEngine(["en", "ru", "de"]))
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    _ = try await settled(setup.session)
    setup.session.pickTo(tag: "de")
    try await waitPhase(
      setup.session,
      .Done(translation: "[de] reluctant", sentence: "[de] He was reluctant to leave."))
    try await eventually { setup.service.state.value.preferences.targetLanguage == "de" }
  }
  @Test("a failed download offers to try again") func aFailedDownloadOffersToTryAgain() async throws
  {
    let setup = TestSetup()
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    try await waitPhase(setup.session, .NeedsDownload(["ru"]))
    setup.session.download()
    try await eventually { setup.engine.hasDownload("ru") }
    setup.engine.completeDownload("ru", failure: true)
    try await waitPhase(setup.session, .Failed(.Download))
  }
  @Test("a card that follows the selection keeps your languages as the selection grows")
  func aCardThatFollowsTheSelectionKeepsYourLanguagesAsTheSelectionGrows() async throws {
    let setup = TestSetup(engine: FakeEngine(["en", "ru", "de"]))
    defer { setup.scope.cancel() }
    let followed = word.copy { $0.followsSelection = true }
    setup.session.follow(selection: followed)
    _ = try await settled(setup.session)
    setup.session.pickTo(tag: "de")
    try await eventually { setup.session.current.value?.to == "de" }
    let longer = followed.copy { $0.text = "reluctant to leave the house at night" }
    setup.session.follow(selection: longer)
    try await waitPhase(
      setup.session, .Done(translation: "[de] reluctant to leave the house at night", sentence: nil)
    )
    #expect(setup.session.current.value?.selection == longer)
    #expect(setup.session.current.value?.to == "de")
  }
  @Test("following after Translate opened the card starts afresh")
  func followingAfterTranslateOpenedTheCardStartsAfresh() async throws {
    let setup = TestSetup(engine: FakeEngine(["en", "ru", "de"]))
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    _ = try await settled(setup.session)
    setup.session.pickFrom(tag: "de")
    try await eventually { setup.session.current.value?.from == "de" }
    setup.session.follow(selection: word.copy { $0.followsSelection = true })
    try await eventually {
      setup.session.current.value?.from == "en"
        && setup.session.current.value?.selection.followsSelection == true
    }
  }
  @Test("the same selection again translates once") func theSameSelectionAgainTranslatesOnce()
    async throws
  {
    let setup = TestSetup(engine: FakeEngine(["en", "ru"]))
    defer { setup.scope.cancel() }
    let followed = word.copy { $0.followsSelection = true }
    setup.session.follow(selection: followed)
    _ = try await settled(setup.session)
    setup.session.follow(selection: followed)
    #expect(setup.engine.translated.filter { $0 == "reluctant" } == ["reluctant"])
  }
  @Test func addedTwoBackToBackSwapsRestoreReadyPair() async throws {
    let setup = TestSetup(engine: FakeEngine(["en", "ru"]))
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    try await waitPhase(
      setup.session,
      .Done(translation: "[ru] reluctant", sentence: "[ru] He was reluctant to leave."))
    setup.session.swap()
    let first = setup.session.current.value
    setup.session.swap()
    #expect(first?.from == "ru")
    #expect(first?.to == "en")
    #expect(setup.session.current.value?.from == "en")
    #expect(setup.session.current.value?.to == "ru")
    try await Task.sleep(for: .milliseconds(50))
    #expect(setup.session.current.value?.from == "en")
    #expect(setup.session.current.value?.to == "ru")
    try await waitPhase(
      setup.session,
      .Done(translation: "[ru] reluctant", sentence: "[ru] He was reluctant to leave."))
  }
  @Test func addedBackToBackPickThenSwapUsesPickedLanguage() async throws {
    let setup = TestSetup(engine: FakeEngine(["en", "ru", "de"]))
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    try await waitPhase(
      setup.session,
      .Done(translation: "[ru] reluctant", sentence: "[ru] He was reluctant to leave."))
    setup.session.pickTo(tag: "de")
    let picked = setup.session.current.value
    setup.session.swap()
    #expect(picked?.to == "de")
    #expect(setup.session.current.value?.from == "de")
    #expect(setup.session.current.value?.to == "en")
    try await waitPhase(
      setup.session,
      .Done(translation: "[en] reluctant", sentence: "[en] He was reluctant to leave."))
    #expect(setup.session.current.value?.from == "de")
    #expect(setup.session.current.value?.to == "en")
  }
  @Test func addedBackToBackFollowReturnsToOriginalSelection() async throws {
    let setup = TestSetup(engine: FakeEngine(["en", "ru"]))
    defer { setup.scope.cancel() }
    let original = word.copy { $0.followsSelection = true }
    let longer = original.copy { $0.text = "reluctant to leave" }
    setup.session.follow(selection: original)
    try await waitPhase(
      setup.session,
      .Done(translation: "[ru] reluctant", sentence: "[ru] He was reluctant to leave."))
    setup.session.follow(selection: longer)
    let followed = setup.session.current.value
    setup.session.follow(selection: original)
    #expect(followed?.selection == longer)
    #expect(setup.session.current.value?.selection == original)
    try await Task.sleep(for: .milliseconds(50))
    #expect(setup.session.current.value?.selection == original)
    try await waitPhase(
      setup.session,
      .Done(translation: "[ru] reluctant", sentence: "[ru] He was reluctant to leave."))
  }

}
