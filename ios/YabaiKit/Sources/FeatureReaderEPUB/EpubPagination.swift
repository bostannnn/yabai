import Foundation

/// One Readium update supplies both the locator and the visible range. The
/// unloaded spread's 0...0 is not a measurement, even when its locator is valid.
extension EpubNavigatorLocation {
    static func measured(_ locator: EpubLocator, range: ClosedRange<Double>, width: Double,
                         publication: EpubPublicationModel, blankColumn: Bool = false) -> Self? {
        let span = range.upperBound - range.lowerBound
        guard span > 0, let count = Int(exactly: (1 / span).rounded()), count > 0,
              let index = Int(exactly: (range.lowerBound / span).rounded()), (0..<count).contains(index),
              let resource = publication.readingOrderIndexOf(locator) else { return nil }
        let page = EpubResourcePage(pageIndex: index, totalPages: count,
            isSecondColumnBlank: index == count - 1 && blankColumn)
        let atEnd = isEpubBookEnd(isLastResource: resource == publication.readingOrder.count - 1,
            isScrollMode: false, pageIndex: index, totalPages: count, scrolledToResourceEnd: nil)
        // The range spans one viewport. Convert one CSS pixel into resource progression.
        let tolerance = width > 0 ? span / width : 0
        return Self(locator: locator, page: page, isAtBookEnd: atEnd && range.upperBound >= 1 - tolerance)
    }
}

/// Lives with a single navigator. Deliver settled pairs synchronously so an
/// exit flush cannot overtake the last accepted location on the main actor.
@MainActor final class EpubPagination {
    private weak var screen: EpubReaderScreenState?
    private(set) var visible: EpubNavigatorLocation?
    private var candidate: EpubNavigatorLocation?
    private var restore: EpubLocator?
    // Page boundaries are rounded down during each reflow. Carry the original
    // unrounded passage through consecutive changes until the reader navigates.
    private(set) var passage: EpubLocator?

    private var awaitingLateCorrection = false
    private var hardLimit: Task<Void, any Error>?
    private var correction: Task<Void, any Error>?
    private var deadline: Task<Void, any Error>?
    private var destination: EpubLocator?
    private var edge: (resource: Int, forward: Bool)?
    private(set) var layoutGeneration = UUID()
    private var reports = 0
    private var issued = 0
    private var accepted = 0

    func attach(_ screen: EpubReaderScreenState) {
        self.screen = screen
        guard screen.openingStatus == .Opening(.FindingPage) else { return }
        restore = screen.initialLocator
        hardLimit = screen.perform { [weak self, sleep = screen.sleep] in
            // Cold WebKit startup can take more than ten seconds. A valid
            // measurement commits immediately and cancels this fallback.
            try await sleep(30_000)
            try Task.checkCancellation()
            guard let self, let screen = self.screen, !screen.initialRestoreLocked else { return }
            self.reconcile()
            if !screen.initialRestoreLocked {
                self.dispose()
                screen.openingStatus = .Failed(.Unknown)
            }
        }
    }

    func movedFromPassage() { passage = nil }

    private func clearPending() {
        deadline?.cancel(); deadline = nil
        correction?.cancel(); correction = nil
        candidate = nil; destination = nil; edge = nil; restore = nil
    }

    /// Retain the last settled passage until Readium reports the new page count.
    func relayout(preserving passage: EpubLocator? = nil) {
        if let passage, self.passage == nil { self.passage = passage }
        let unmeasured = self.passage ?? (candidate == nil ? restore : nil)
        layoutGeneration = UUID()
        accepted = issued
        clearPending()
        restore = unmeasured
        visible = nil
    }

    func dispose() {
        relayout()
        hardLimit?.cancel(); hardLimit = nil
        restore = nil; passage = nil; awaitingLateCorrection = false
        screen = nil
    }

    private func commit(_ event: EpubNavigatorLocation) throws {
        guard let screen else { return }
        clearPending()
        hardLimit?.cancel(); hardLimit = nil
        guard event != visible else { return }
        // Native swipes can settle without going through navigate(to:). A
        // repeated report for the same window is still part of the reflow.
        if let visible, !isSameEpubResource(visible.locator.href, event.locator.href)
            || (event.page.totalPages != nil && visible.page.pageIndex != event.page.pageIndex) {
            movedFromPassage()
        }
        visible = event
        if screen.readerTouched { awaitingLateCorrection = false }
        try screen.acceptLocation(event, restoring: awaitingLateCorrection)
    }

    private func expire(after milliseconds: Int64) {
        guard deadline == nil, let screen else { return }
        deadline = screen.perform { [weak self, sleep = screen.sleep] in
            try await sleep(milliseconds)
            try Task.checkCancellation()
            self?.reconcile()
        }
    }

    func reconcile() {
        guard let screen else { return }
        guard var latest = screen.navigator?.measuredLocation() ?? candidate else {
            clearPending()
            return
        }
        // A synchronous sample doesn't include the optional blank-column probe.
        if let known = candidate ?? visible, known.locator == latest.locator,
           known.page.pageIndex == latest.page.pageIndex, known.page.totalPages == latest.page.totalPages,
           known.isAtBookEnd == latest.isAtBookEnd {
            latest = known
        }
        // A WebKit scroll or blank-column probe can report its final result
        // after the fallback opened. It still belongs to the restore.
        if !screen.initialRestoreLocked { awaitingLateCorrection = true }
        do { try commit(latest) } catch { screen.report(error) }
    }

    // A reflow can move the leading edge of the page containing the origin.
    func shows(_ origin: EpubLocator, in event: EpubNavigatorLocation) -> Bool {
        if origin == event.locator { return true }
        guard isSameEpubResource(origin.href, event.locator.href),
              origin.locations.fragments.isEmpty, epubFragment(origin.href) == nil, origin.text.highlight == nil,
              let progress = origin.locations.progression, (0...1).contains(progress),
              let count = event.page.totalPages, count > 0 else { return false }
        return correctionTarget(origin, event) == nil
    }

    private func correctionTarget(_ saved: EpubLocator, _ event: EpubNavigatorLocation) -> EpubLocator? {
        guard saved.locations.fragments.isEmpty, epubFragment(saved.href) == nil, saved.text.highlight == nil,
              let progress = saved.locations.progression, (0...1).contains(progress),
              let count = event.page.totalPages, count > 0 else { return nil }
        // Progression increases in reading order, including RTL. Match Readium's
        // one CSS pixel allowance when snapping a leading edge to a window.
        let width = Double(screen?.window.width ?? 0)
        let tolerance = width > 0 ? 1 / width : 0
        let intended = min(Double(count - 1), floor(progress * Double(count) + tolerance))
        guard !isSameEpubResource(saved.href, event.locator.href) || Double(event.page.pageIndex) != intended else { return nil }
        var target = saved
        target.locations.progression = (intended + 0.5) / Double(count)
        return target
    }

    func awaitingProbe(_ event: EpubNavigatorLocation) {
        guard screen?.initialRestoreLocked == false else { return }
        candidate = event
        expire(after: 1_500)
    }

    func receive(_ event: EpubNavigatorLocation, paginated: Bool = true) throws {
        guard let screen else { return }
        reports += 1
        guard paginated else { return try commit(event) }
        if let restore, correctionTarget(restore, event) != nil {
            candidate = event
            expire(after: 1_500)
            if correction == nil {
                // Let the first coalesced scroll settle. Neither duplicate reports
                // nor a suspended go(to:) can push the deadline out.
                correction = screen.perform { [weak self, sleep = screen.sleep] in
                    try await sleep(350)
                    try Task.checkCancellation()
                    guard let self, let latest = self.candidate, let target = self.correctionTarget(restore, latest),
                          let driver = self.screen?.navigator else { return }
                    _ = try await driver.jump(to: target, animated: false)
                }
            }
            return
        }
        if screen.initialRestoreLocked, shouldWait(event) {
            candidate = event
            expire(after: 650)
            return
        }
        try commit(event)
    }

    // Readium can refuse a second request while the first is suspended.
    // Only successful requests supersede a target. A relayout invalidates
    // even a successful return from the old layout.
    func navigate(to target: EpubLocator?, move: () async throws -> Bool) async throws -> Bool {
        issued += 1
        let id = issued
        let before = reports
        let moved = try await move()
        guard moved, id > accepted, screen != nil else { return moved }
        accepted = id
        movedFromPassage()
        // A report may arrive inside the await. Re-evaluate only that report,
        // never the preceding request's candidate, against the new target.
        let duringMove = reports == before ? nil : candidate ?? visible
        clearPending()
        awaitingLateCorrection = false
        destination = target
        if let duringMove {
            try receive(duringMove)
        } else if target != nil {
            expire(after: 650)
        }
        return true
    }

    private func shouldWait(_ event: EpubNavigatorLocation) -> Bool {
        if let destination {
            return !isSameEpubResource(destination.href, event.locator.href)
                || correctionTarget(destination, event) != nil
        }
        guard let model = screen?.publication?.model, let visible,
              let origin = model.readingOrderIndexOf(visible.locator),
              let resource = model.readingOrderIndexOf(event.locator),
              let count = event.page.totalPages else { return false }
        // Native swipes don't go through goForward/goBackward. Infer a single
        // pending crossing from the first report in the adjacent resource.
        if edge == nil, abs(resource - origin) == 1 { edge = (resource, resource > origin) }
        guard let edge, edge.resource == resource else { return false }
        return event.page.pageIndex != (edge.forward ? 0 : count - 1)
    }
}
