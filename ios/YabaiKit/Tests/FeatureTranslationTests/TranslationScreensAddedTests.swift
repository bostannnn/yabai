import CoreModel
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers
import YabaiUI

@testable import FeatureTranslation

@MainActor struct TranslationScreensAddedTests {
  private func selection(_ text: String, follows: Bool = false) -> ReaderTextSelection {
    .init(
      text: text, bookLanguage: "en", bounds: CGRect(x: 140, y: 205, width: 75, height: 20),
      followsSelection: follows)
  }

  @Test func addedLiveCardExpansionResetAndPageDismissal() async throws {
    let setup = TestSetup(engine: FakeEngine(["en", "ru"]))
    defer { setup.scope.cancel() }
    var copied = ""
    let owner = ReaderTranslationOverlayState(
      session: setup.session, service: setup.service, paste: { copied = $0 })
    let task = Task { await owner.observeSelection() }
    defer { task.cancel() }
    setup.session.open(selection: selection("one two three"))
    try await waitForScreen { owner.panel?.result != nil }
    #expect(owner.panel?.asCard == true)
    #expect(owner.panel?.anchor(CGPoint(x: 10, y: 20))?.origin == CGPoint(x: 130, y: 185))
    #expect(owner.panel?.clearance == AppAnchoredCardClearance())
    owner.copy()
    #expect(copied == "[ru] one two three")
    owner.openFull()
    #expect(owner.panel?.asCard == false && owner.expanded)
    setup.session.open(selection: selection("one"))
    try await waitForScreen { owner.panel?.source == "one" }
    #expect(owner.panel?.asCard == true && !owner.expanded)
    owner.close()
    #expect(setup.session.current.value == nil && owner.panel == nil)
    setup.session.open(selection: selection("one two three four"))
    try await waitForScreen { owner.panel?.passage == true }
    #expect(owner.panel?.asCard == false)
    setup.session.follow(selection: selection("one two three four", follows: true))
    try await waitForScreen { owner.panel?.follows == true }
    #expect(owner.panel?.asCard == true && owner.panel?.headword == false)
    let anchor = try #require(owner.panel?.anchor(CGPoint(x: 10, y: 20)))
    #expect(anchor.minY == 185 && anchor.maxY == 205)
    #expect(owner.panel?.clearance == AppAnchoredCardClearance(above: 56, below: 56, beside: 24))
    owner.pageTapped()
    #expect(setup.session.current.value == nil && owner.panel == nil)
  }

  @Test func addedProviderPersistsAndMissingKeyOpensDialog() async throws {
    let http = deepLFixture()
    let keys = MemoryKeys(nil)
    let setup = TestSetup(client: DeepLClient(httpClient: http.session), keys: keys)
    defer { setup.scope.cancel() }
    let owner = ReaderTranslationOverlayState(session: setup.session, service: setup.service)
    let task = Task { await owner.observeService() }
    defer { task.cancel() }
    setup.service.start()
    try await waitForScreen { owner.state.ready }
    owner.providerOpen = true
    owner.pickProvider(.DeepL)
    #expect(
      owner.dialog != nil && !owner.providerOpen && setup.preferences.flow.value.provider == .Device
    )
    owner.dialog = nil
    try await keys.save(key: "fake:fx")
    try await waitForScreen { owner.state.deepL.hasKey }
    owner.pickProvider(.DeepL)
    try await waitForScreen { owner.state.provider == .DeepL }
    #expect(setup.preferences.flow.value.provider == .DeepL)
    owner.pickProvider(.Device)
    try await waitForScreen { owner.state.provider == .Device }
    #expect(setup.preferences.flow.value.provider == .Device)
  }

  @Test func addedMenuSearchGroupsAndSessionPick() async throws {
    let setup = TestSetup(engine: FakeEngine(["en", "ru"]))
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    _ = try await settled(setup.session)
    let owner = ReaderTranslationOverlayState(session: setup.session, service: setup.service)
    let menu = owner.menu
    menu.show(.into)
    #expect(Set(menu.installed.map(\.tag)) == ["en", "ru"])
    #expect(Set(menu.available.map(\.tag)) == ["de", "he"])
    menu.filter("  " + TranslationLanguages.displayName("de").uppercased() + "  ")
    #expect(menu.installed.isEmpty && menu.available.map(\.tag) == ["de"])
    menu.filter("deutsch")
    #expect(menu.available.map(\.tag) == ["de"])
    menu.pick("de", onPick: owner.pickTo)
    #expect(menu.open == nil && menu.shown == .into && menu.available.map(\.tag) == ["de"])
    #expect(setup.session.current.value?.to != "de")
    menu.left()
    #expect(setup.session.current.value?.to == "de")
    menu.show(.from)
    #expect(menu.query.isEmpty)
    menu.pick("ru", onPick: owner.pickFrom)
    menu.left()
    #expect(setup.session.current.value?.from == "ru")
    menu.show(.from)
    menu.pick(nil, onPick: owner.pickFrom)
    menu.left()
    #expect(setup.session.current.value?.from == "en")
    menu.filter("zzzz")
    #expect(menu.installed.isEmpty && menu.available.isEmpty)
    menu.show(.into)
    #expect(menu.installed.count == 2)
  }

  @Test func addedPhasePresentationAndFallback() {
    func model(_ phase: TranslationPhase, full: Bool = false, selection: ReaderTextSelection = word)
      -> TranslationPanelModel
    {
      TranslationPanelModel(
        .init(selection: selection, from: "en", to: "fr", phase: phase), state: .init(),
        expanded: full)
    }
    let french = TranslationLanguages.displayName("fr")
    #expect(model(.PickLanguage).phase == .pick)
    #expect(
      model(.NeedsDownload(["fr"])).phase
        == .prompt(
          "Download \(french)?",
          "A one-time download. After that it works with no internet."))
    #expect(model(.Downloading(["fr"])).phase == .downloading("Getting \(french) ready"))
    let translating = model(.Translating)
    #expect(
      translating.phase == .translating && !translating.showProvider && translating.result == nil)
    let done = TranslationPhase.Done(translation: "réticent", sentence: "Il hésitait à partir.")
    #expect(model(done).sentence == "Il hésitait à partir.")
    #expect(model(done).originalSentence == nil)
    #expect(model(done, full: true).originalSentence == "He was reluctant to leave.")
    let long = model(done, selection: selection("He was reluctant to leave."))
    #expect(long.passage && long.sentence == nil && !long.headword)
    let fallback = model(.Done(translation: "réticent", sentence: nil, fallback: .Unreachable))
    #expect(fallback.sentence == nil && fallback.provider == .Device)
    #expect(fallback.caption == "DeepL couldn't be reached, so this device translated.")
    for (reason, line) in [
      (TranslationFailure.Download, TranslationCopy.DownloadFailed),
      (.Translate, TranslationCopy.TranslateFailed), (.DeepL, TranslationCopy.DeepLFailedTranslate),
    ] {
      let failed = model(.Failed(reason))
      #expect(failed.phase == .failed(line) && failed.showProvider && failed.result == nil)
    }
  }

  @Test func addedTryAgainAfterFailure() async throws {
    let setup = TestSetup()
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    try await waitPhase(setup.session, .NeedsDownload(["ru"]))
    let owner = ReaderTranslationOverlayState(session: setup.session, service: setup.service)
    owner.session.download()
    try await eventually { setup.engine.hasDownload("ru") }
    setup.engine.completeDownload("ru", failure: true)
    try await waitPhase(setup.session, .Failed(.Download))
    owner.session.retry()
    try await eventually { setup.engine.hasDownload("ru") }
    setup.engine.completeDownload("ru")
    _ = try await settled(setup.session, by: .Device)
  }

  @Test func addedDialogValidationSpinnerRefusalAndRemoval() async throws {
    let http = deepLFixture(status: 403)
    let keys = MemoryKeys(nil)
    let setup = TestSetup(client: .init(httpClient: http.session), keys: keys)
    defer { setup.scope.cancel() }
    setup.service.start()
    try await eventually { setup.service.state.value.ready }
    let account = try #require(setup.service.deepL)
    let dialog = DeepLKeyDialogState(account: account, hasKey: false)
    var dismissed = false
    dialog.edit("  ")
    dialog.beginCheck()
    dialog.remove { dismissed = true }
    #expect(!dialog.checking && !dialog.canSave && !dialog.hasKey && !dismissed)
    dialog.edit("refused")
    dialog.beginCheck()
    #expect(dialog.checking && !dialog.canSave)
    await dialog.save { dismissed = true }
    #expect(!dialog.checking && !dismissed && dialog.problem == .validation(.KeyRefused))
    #expect(
      dialog.supporting == "DeepL didn't accept this key. Copy it again from your DeepL account.")
    dialog.edit("another")
    #expect(dialog.problem == nil && dialog.canSave)
    try await keys.save(key: "saved")
    try await eventually { account.state.value.hasKey }
    let editing = DeepLKeyDialogState(account: account, hasKey: true)
    #expect(editing.hasKey)
    editing.remove { dismissed = true }
    try await eventually { keys.flow.value == nil }
    #expect(dismissed)
  }

  @Test func addedSettingsGroupsUsageAndSystemRemoval() async throws {
    let http = deepLFixture()
    let setup = TestSetup(
      engine: FakeEngine(["en", "ru"]), client: .init(httpClient: http.session),
      keys: MemoryKeys(nil))
    defer { setup.scope.cancel() }
    let settings = TranslationSettingsState(service: setup.service)
    let task = Task { await settings.observe() }
    defer { task.cancel() }
    try await waitForScreen { settings.languages.count == 2 }
    #expect(settings.keyLine == nil && settings.usage == nil)
    #expect(settings.languages.first { $0.language.tag == "en" }?.supporting == "Built in")
    #expect(settings.languages.allSatisfy { $0.trailing == .none })
    #expect(
      TranslationSettingsState.removalCaption
        == "To remove a language, open the Settings app › Apps › Translate.")
    settings.pick(.DeepL)
    let dialog = try #require(settings.dialog)
    dialog.edit("newkey:fx")
    dialog.beginCheck()
    await dialog.save { settings.dialog = nil }
    try await waitForScreen { settings.onDeepL && settings.usage != nil }
    #expect(settings.keyLine == "Free plan · ••••wkey:fx")
    #expect(settings.usage?.line == TranslationCopy.usage(used: 10, limit: 500000))
    #expect(settings.usage?.fraction == Double(Float(10) / 500000))
    settings.toggle()
    settings.pickTarget("en")
    try await waitForScreen { !settings.openOnSelect && settings.target == "en" }
    settings.add("de")
    try await waitForScreen {
      settings.languages.contains { $0.language.tag == "de" && $0.trailing == .spinner }
        && setup.engine.hasDownload("de")
    }
    setup.engine.completeDownload("de")
    try await waitForScreen {
      settings.languages.count == 3 && settings.languages.allSatisfy { $0.trailing == .none }
    }
    #expect(setup.engine.deletes.isEmpty)
  }

  @Test func addedLandscapeUsesFullRightPanelAndPortraitHasHandle() {
    let landscape = CGSize(width: 852, height: 393)
    let portrait = CGSize(width: 393, height: 852)
    #expect(
      appFloatingPanelFrame(container: landscape, contentHeight: 393)
        == CGRect(x: 492, y: 0, width: 360, height: 393))
    #expect(TranslationPanelModel.sheetBodyHeight(landscape) == 393 - AppLayout.rowHeight)
    let safeArea = CGSize(width: 402, height: 778)
    #expect(TranslationPanelModel.sheetBodyHeight(safeArea, windowHeight: 874)
      == 874 * 0.7 - AppLayout.rowHeight - AppLayout.gridGap)
    #expect(
      TranslationPanelModel.sheetBodyHeight(portrait) == 852 * 0.7 - AppLayout.rowHeight
        - AppLayout.gridGap)
  }

  @Test func addedPhoneCopy() {
    #expect(TranslationCopy.AvailableToDownload == "Available to download")
    #expect(
      TranslationCopy.ThisTablet == "This device"
        && TranslationCopy.OnThisTablet == "On this device")
    #expect(TranslationCopy.OnThisDevice == "Translated on this device")
    #expect(
      TranslationCopy.DeepLKeyWhere == "deepl.com › Account › API Keys. Kept on this device only")
    #expect(TranslationCopy.DeepLDialogBody.contains("better than the device does"))
    #expect(TranslationCopy.DeepLFailedTranslate.contains("switch to This device below."))
    #expect(
      TranslationCopy.TranslateFailed
        == "Something went wrong on this device. Try again, or open it in another app.")
  }

  @Test func addedSettingsAndDialogRenders393() async throws {
    let http = deepLFixture()
    let setup = TestSetup(
      engine: FakeEngine(["en", "ru"]), client: .init(httpClient: http.session),
      keys: MemoryKeys("fake:fx"))
    defer { setup.scope.cancel() }
    setup.service.start()
    try await eventually { setup.service.state.value.ready }
    let account = try #require(setup.service.deepL)
    account.refreshUsage()
    try await eventually { setup.service.state.value.deepL.usage != nil }
    try await render(
      TranslationSettingsContent(service: setup.service).padding(AppLayout.gutter)
        .fixedSize(horizontal: false, vertical: true), name: "settings", height: 1080)
    try await render(
      DeepLKeyDialog(account: account, hasKey: true, onDismissRequest: {})
        .padding(AppLayout.dialogInset), name: "dialog")
  }

  @Test(arguments: [false, true]) func addedTranslationRender393(sheet: Bool) async throws {
    let setup = TestSetup()
    defer { setup.scope.cancel() }
    let owner = ReaderTranslationOverlayState(session: setup.session, service: setup.service)
    let text = sheet ? "He was reluctant to leave the warm kitchen." : "reluctant"
    owner.receive(
      .init(
        selection: selection(text), from: "en", to: "fr",
        phase: .Done(
          translation: sheet ? "Il hésitait à quitter la cuisine bien chaude." : "réticent",
          sentence: sheet ? nil : "Il hésitait à partir.")))
    let panel = try #require(owner.panel)
    try await render(
      TranslationSurface(
        owner: owner, panel: panel, size: CGSize(width: 393, height: 852), origin: .zero
      )
      .environment(\._accessibilityReduceMotion, true), name: sheet ? "sheet" : "card")
  }
  private func render<V: View>(_ view: V, name: String, height: CGFloat = 852) async throws {
    let renderer = ImageRenderer(
      content: view.frame(width: 393, height: height, alignment: .top)
        .background(DesignTokens.graphite.colors.surface.color)
        .appTheme(DesignTokens.graphite).transaction { $0.disablesAnimations = true })
    renderer.scale = 1
    _ = renderer.cgImage
    for _ in 0..<4 { await Task.yield() }
    let image = try #require(renderer.cgImage)
    #expect(image.width == 393 && image.height == Int(height))
    let data = try #require(image.dataProvider?.data)
    let bytes = try #require(CFDataGetBytePtr(data))
    #expect(Set(stride(from: 0, to: CFDataGetLength(data), by: 4).map { bytes[$0] }).count > 20)
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent(".build/slice57-renders")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let url = root.appendingPathComponent(name + ".png")
    let output = try #require(
      CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(output, image, nil)
    #expect(CGImageDestinationFinalize(output))
  }
}
