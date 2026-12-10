import CoreModel
import FeatureReaderCore
import FeatureTranslation
import Foundation
import Observation

enum EpubSelectionAction: String, CaseIterable { case Translate, Copy }
func epubSelectionActions(translation: EpubSelectionTranslation?) -> [EpubSelectionAction] {
    translation?.openOnSelect == false ? [.Translate, .Copy] : [.Copy]
}
@MainActor func withCurrentSelection(navigator: (any EpubNavigatorDriving)?, bookLanguage: String?, follows: Bool = false,
                                     block: (ReaderTextSelection) -> Void) async throws {
    guard let navigator, var selection = try await navigator.currentSelection(), !trimmed(selection.text).isEmpty else { return }
    try Task.checkCancellation()
    selection.bookLanguage = bookLanguage; selection.followsSelection = follows
    if !selection.isShort && !follows { navigator.clearSelection() }
    block(selection)
}
@MainActor @Observable final class EpubSelectionFollower {
    static let FollowDelayMillis: Int64 = 300
    static let GoneDelayMillis: Int64 = 250
    private(set) var fingerOnPage = false
    private(set) var isSelecting = false
    private var wasShown = false
    private var changePending = false
    private let scope: ReaderTaskScope
    private let sleep: EpubReaderSleep
    private let navigator: () -> (any EpubNavigatorDriving)?
    private let language: () -> String?
    private let translation: () -> EpubSelectionTranslation?
    private var followTask: Task<Void, any Error>?
    private var clearTask: Task<Void, any Error>?
    init(scope: ReaderTaskScope, sleep: @escaping EpubReaderSleep, navigator: @escaping () -> (any EpubNavigatorDriving)?,
         language: @escaping () -> String?, translation: @escaping () -> EpubSelectionTranslation?) {
        self.scope = scope; self.sleep = sleep; self.navigator = navigator; self.language = language; self.translation = translation
    }
    func pageTouched(_ down: Bool) {
        fingerOnPage = down
        if down { followTask?.cancel() }
        else if changePending { scheduleFollow() }
    }
    func translate() async throws {
        try await withCurrentSelection(navigator: navigator(), bookLanguage: language()) { translation()?.onTranslate($0) }
    }
    func copy(to clipboard: (String) -> Void) async throws {
        try await withCurrentSelection(navigator: navigator(), bookLanguage: nil) { clipboard($0.text) }
        navigator()?.clearSelection(); selectionCleared()
    }
    func selectionChanged() {
        isSelecting = true; clearTask?.cancel()
        guard translation()?.openOnSelect == true else { return }
        changePending = true; scheduleFollow()
    }
    private func scheduleFollow() {
        followTask?.cancel()
        guard !fingerOnPage else { return }
        followTask = scope.launch { @MainActor [weak self] in
            guard let self else { return }
            try await sleep(Self.FollowDelayMillis); try Task.checkCancellation()
            guard !fingerOnPage else { return }
            changePending = false
            try await withCurrentSelection(navigator: navigator(), bookLanguage: language(), follows: true) { translation()?.onFollow($0) }
        }
    }
    func selectionCleared() {
        isSelecting = false; clearTask?.cancel()
        clearTask = scope.launch { @MainActor [weak self] in
            guard let self else { return }
            try await sleep(Self.GoneDelayMillis); try Task.checkCancellation()
            changePending = false; followTask?.cancel(); translation()?.onCleared()
        }
    }
    func translationShown(_ shown: Bool) {
        if wasShown && !shown { followTask?.cancel(); changePending = false; navigator()?.clearSelection() }
        wasShown = shown
    }
    func dispose() { followTask?.cancel(); clearTask?.cancel(); changePending = false }
}
