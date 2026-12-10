import CoreModel
import FeatureReaderCore
import Foundation
import Observation
import YabaiUI

@MainActor @Observable final class EpubNoteReturnEffects {
    private(set) var jump: EpubNoteReturn?
    private(set) var arrived = false
    private(set) var message: AppToastMessage?
    private let scope: ReaderTaskScope
    private let sleep: EpubReaderSleep
    private var toast: AppToastState?
    private var markTask: Task<Void, any Error>?
    private weak var markedNavigator: (any EpubNavigatorDriving)?
    init(scope: ReaderTaskScope, sleep: @escaping EpubReaderSleep) { self.scope = scope; self.sleep = sleep }
    func begin(_ jump: EpubNoteReturn, toast: AppToastState, onReturn: @escaping @MainActor @Sendable () -> Void) {
        clear(); self.jump = jump; self.toast = toast
        let message = AppToastMessage(text: epubNoteReturnLabel(jump.page), icon: .back, actionLabel: "Back", onAction: onReturn)
        self.message = message; toast.show(message)
    }
    func locationChanged(_ href: String?) {
        guard let jump else { return }
        if href.map({ textEquals($0, jump.noteHref) }) == true { arrived = true }
        else if arrived { clear() }
    }
    func clear() {
        if let message { toast?.dismiss(message) }
        message = nil; jump = nil; arrived = false
    }
    func mark(_ link: EpubLink, navigator: any EpubNavigatorDriving, tint: AppRGBA) {
        markTask?.cancel(); markedNavigator?.unmarkNote()
        guard let fragment = epubFragment(link.href) else { return }
        markedNavigator = navigator
        let locator = EpubLocator(href: epubRemoveFragment(link.href), mediaType: "application/xhtml+xml", locations: .init(fragments: [fragment]))
        markTask = scope.launch { @MainActor [sleep] in
            try await sleep(EpubNoteMarkDelayMillis); try Task.checkCancellation()
            navigator.markNote(locator, tint: tint)
            defer { navigator.unmarkNote() }
            try await sleep(EpubNoteMarkMillis); try Task.checkCancellation()
        }
    }
    func dispose() { markTask?.cancel(); markedNavigator?.unmarkNote(); clear() }
}

/// The card consumes only scroll left over at the top; upward motion first pays back its drag.
@MainActor @Observable final class EpubFootnoteDrag {
    private(set) var offset: Float = 0
    func scroll(unconsumedY: Float, userInput: Bool = true) {
        guard userInput else { return }
        if unconsumedY > 0 { offset += unconsumedY }
        else if offset > 0 { offset = max(0, offset + unconsumedY) }
    }
    func release(velocity: Float) -> Bool {
        let dismiss = offset > 0 && (offset > EpubFootnoteDismissDistance || velocity > EpubFootnoteDismissVelocity)
        offset = 0
        return dismiss
    }
}
