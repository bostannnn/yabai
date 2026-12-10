import CoreModel
import FeatureReaderCore
import FeatureTranslation
import Foundation
import Testing
@testable import FeatureReaderEPUB

private struct EpubTestTranslationEngine: TranslationEngine {
    func supportedLanguages() async -> Set<String> { ["en", "ru"] }
    func downloadedLanguages() async throws -> Set<String> { ["en", "ru"] }
    func download(tag: String) async throws {}
    func delete(tag: String) async throws {}
    func translate(text: String, from: String, to: String) async throws -> String { "translated" }
}
private final class EpubTestTranslationPreferences: TranslationPreferencesStore {
    let value = CurrentValueFlow(TranslationPreferences(targetLanguage: "ru"))
    var preferences: ModelFlow<TranslationPreferences> { value.flow }
    func update(_ transform: @escaping @Sendable (TranslationPreferences) -> TranslationPreferences) async throws { value.set(transform(value.value)) }
}
@MainActor struct EpubSelectionScreensAddedTests {
    @Test("Added: selection actions, Copy and long-selection clearing")
    func addedSelectionActions() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        var translation = EpubSelectionTranslation(openOnSelect: false, isOpen: false, onTranslate: { _ in }, onFollow: { _ in }, onCleared: {})
        #expect(epubSelectionActions(translation: nil) == [.Copy])
        #expect(epubSelectionActions(translation: translation) == [.Translate, .Copy])
        translation.openOnSelect = true; #expect(epubSelectionActions(translation: translation) == [.Copy])
        h.navigator.selected = .init(text: "one word")
        var copied = ""
        try await h.screen.selection.copy { copied = $0 }
        #expect(copied == "one word" && h.navigator.selected == nil)
        h.navigator.selected = .init(text: "more than three selected words")
        var chosen: ReaderTextSelection?
        try await withCurrentSelection(navigator: h.navigator, bookLanguage: "en") { chosen = $0 }
        #expect(chosen?.bookLanguage == "en")
        #expect(h.navigator.selected == nil)
    }
    @Test("Added: selection follower waits for touch release and feeds TranslationSession")
    func addedFollowerFeedsSession() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        let service = TranslationService(engine: EpubTestTranslationEngine(), preferencesStore: EpubTestTranslationPreferences(), scope: h.scope)
        let session = TranslationSession(service: service, scope: h.scope)
        service.state.set(.init(loaded: true, supported: ["en", "ru"], downloaded: ["en", "ru"],
            preferences: .init(targetLanguage: "ru"), deviceLanguage: "ru", deepL: .init(loaded: true), preferencesLoaded: true))
        let follower = EpubSelectionFollower(scope: h.scope, sleep: { try await h.clock.sleep($0) }, navigator: { h.navigator }, language: { "en" },
            translation: { epubSelectionTranslation(session: session, state: service.state.value, isOpen: session.current.value != nil, hideChrome: h.screen.hideChrome) })
        defer { follower.dispose(); session.close() }
        h.navigator.selected = .init(text: "A word", before: "Before ", after: " after.")
        follower.pageTouched(true); follower.selectionChanged()
        await h.clock.advance(500); #expect(session.current.value == nil)
        follower.pageTouched(false)
        try await epubEventually { await h.clock.pending > 0 }
        await h.clock.advance(299); #expect(session.current.value == nil)
        await h.clock.advance(1)
        try await epubEventually { session.current.value != nil }
        #expect(session.current.value?.selection.text == "A word")
        #expect(session.current.value?.selection.bookLanguage == "en")
        #expect(session.current.value?.selection.followsSelection == true)
        #expect(!h.screen.overlay.isVisible && h.navigator.clears == 0)
        h.navigator.selected = nil; follower.selectionCleared()
        try await epubEventually { await h.clock.pending > 0 }
        await h.clock.advance(249); #expect(session.current.value != nil)
        await h.clock.advance(1); try await epubEventually { session.current.value == nil }
    }
}
