import CoreModel
import FeatureReaderCore
import SwiftUI
import Observation
import YabaiUI

@MainActor @Observable final class EpubNoteReturnEffects {
    private(set) var jump: EpubNoteReturn?
    private(set) var arrived = false
    private let scope: ReaderTaskScope
    private let sleep: EpubReaderSleep
    private var markTask: Task<Void, any Error>?
    private weak var markedNavigator: (any EpubNavigatorDriving)?
    init(scope: ReaderTaskScope, sleep: @escaping EpubReaderSleep) { self.scope = scope; self.sleep = sleep }
    /// Arm before navigation (arrival can be synchronous). A refused jump restores the previous visit.
    func begin(_ jump: EpubNoteReturn) -> () -> Void {
        let previous = arrived ? self.jump : nil
        // Another note on the page already open moves nothing, so its arrival would never be reported.
        arrived = previous == jump
        self.jump = jump
        return {
            guard self.jump == jump, !self.arrived else { return }
            self.jump = previous
            self.arrived = previous != nil
        }
    }
    func locationChanged(_ href: String?) {
        guard let jump else { return }
        if href.map({ textEquals($0, jump.noteHref) }) == true { arrived = true }
        else if arrived { clear() }
    }
    func clear() {
        jump = nil
        arrived = false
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

/// Takes the dock's place, clear of the notes, and moves above the dock while that is out.
struct EpubNoteReturnPill: View {
    let screen: EpubReaderScreenState

    var body: some View {
        let label = screen.noteReturnLabel
        let dockVisible = screen.overlay.isVisible
        let rise = dockVisible ? LoopReaderLayout.barHeight + AppLayout.gridGap
            : (LoopReaderLayout.barHeight - LoopReaderLayout.pillHeight) / 2
        ZStack {
            if let label {
                LoopReaderPill(label, icon: .ArrowBack, action: screen.back)
                    .transition(.opacity)
                    .onAppear { AccessibilityNotification.Announcement(label).post() }
            }
        }
        .padding(.horizontal, LoopReaderLayout.gutter)
        .padding(.bottom, screen.dockBottom + rise)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .ignoresSafeArea(.container, edges: .bottom)
        .animation(screen.reduceMotion ? nil : AppMotion.effects, value: label)
        .animation(screen.reduceMotion ? nil : AppMotion.spatial, value: dockVisible)
    }
}
