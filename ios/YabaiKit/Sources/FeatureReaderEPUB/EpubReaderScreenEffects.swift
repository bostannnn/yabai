import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import FeatureTranslation
import Foundation
import YabaiUI

extension EpubReaderScreenState {
    func configure(window: CGSize, safeArea: ReaderFrameInsets, appBackgroundIsLight: Bool) {
        let changed = self.window != window || self.safeArea != safeArea
        if changed { navigator?.pagination.relayout(preserving: initialRestoreLocked && reflowablePages ? currentLocator : nil) }
        self.window = window; self.safeArea = safeArea; landscape = window.width > window.height
        self.appBackgroundIsLight = appBackgroundIsLight
        var next = preferences
        if !next.layoutModeOverride { next.layoutMode = automaticLayout }
        if !next.themeOverride { next.theme = defaultEpubPageColor(lastPicked: display.pageColor.pickFlow.value.name, appBackgroundIsLight: appBackgroundIsLight) }
        if next != preferences { setPreferences(next) }
        navigator?.insets = contentInsets
        if changed { curl.cancel(); updateCurl() }
    }
    func setPreferences(_ next: EpubReaderPreferences) {
        let layoutChanged = preferences.layoutMode != next.layoutMode || preferences.pageTurnStyle != next.pageTurnStyle
        let needsReflow = preferences.navigatorPreferencesModel() != next.navigatorPreferencesModel()
        if needsReflow {
            let preserve = initialRestoreLocked && publication?.model.metadata.layout != .FIXED
            navigator?.pagination.relayout(preserving: preserve ? (navigator?.currentLocation ?? currentLocator) : nil)
        }
        preferences = next
        if next.typographyMode == .Original { panels.fontPickerOpen = false }
        if layoutChanged { curl.cancel() }
        if needsReflow { navigator?.submitPreferences(next); navigator?.insets = contentInsets }
        updateCurl(); persistPreferences()
    }
    func editPreferences(_ edit: (inout EpubReaderPreferences) -> Void) { var next = preferences; edit(&next); setPreferences(next) }
    func pickColor(_ color: ReaderPageColor) {
        editPreferences { $0.theme = color; $0.themeOverride = true }
        display.pageColor.setLastPicked(name: color.rawValue)
    }
    func pickPages(_ choice: EpubPagesChoice) {
        editPreferences { $0.layoutModeOverride = choice.layoutMode != nil; $0.layoutMode = choice.layoutMode ?? automaticLayout }
    }
    func setPageNumbers(_ visible: Bool) { pageNumbersVisible = visible; display.pageNumbers.setVisible(visible: visible) }
    func updateCurl() {
        curl.enabled = !reduceMotion && preferences.pageTurnStyle == .Curl && preferences.layoutMode != .Scroll && publication?.model.metadata.layout != .FIXED
        curl.twoPageSpread = preferences.layoutMode == .DoublePage
        curl.rightToLeft = (navigator?.effectiveReadingProgression ?? publication?.model.metadata.readingProgression) == .RTL
        curl.bounds = .init(left: 0, top: 0, right: Int(window.width), bottom: Int(window.height))
    }
    func persistPreferences() {
        guard restoredSessionState, store.isHydratedFlow.value, publication != nil else { return }
        store.updateSession(item: item, pageCount: pageCount > 0 ? pageCount : nil, preferences: buildEpubPreferencesMap(preferences))
    }
    func saveReadingPosition(locator: EpubLocator?, page: Int, progress: Double, finished: Bool) throws {
        // A Readium position can span multiple screens, or the last screen can span several positions.
        // Keep the exact locator for reopening even when reporting terminal progress to the library.
        var position = try buildCurrentReaderLocator(locator: locator, page: page > 0 ? page : nil, percent: progress)
        if finished {
            if pageCount > 0 { position.page = pageCount }
            position.percent = 1
        }
        store.saveProgress(item: item, locator: position, isFinished: finished,
            syncState: .DIRTY, pageCount: pageCount > 0 ? pageCount : nil)
    }
    func persist(positionSaved: Bool = false) throws {
        let saved = notes.jump
        let locator = saved?.locator ?? currentLocator, page = saved?.page ?? currentPage, progress = saved?.progress ?? currentProgress
        guard restoredSessionState, store.isHydratedFlow.value,
              shouldFlushEpubReaderProgress(navigatorShowedBook: initialRestoreLocked, restoreProgressSnapshot: restoredProgress,
                currentLocator: locator, currentPage: page, currentProgress: progress) else { return }
        // An unresolved seek has only moved the slider. Keep the last confirmed location.
        if !positionSaved && positionMovedSinceOpen && ((!navigationPending && navigator?.scrollJumpPending != true) || saved != nil) {
            try saveReadingPosition(locator: locator, page: page, progress: progress, finished: resumeIsFinished)
        }
        var values = buildEpubPreferencesMap(preferences)
        for (key, value) in readerSessionChapterPreferences(position: currentChapter) { values[key] = value }
        store.updateSession(item: item, pageCount: pageCount > 0 ? pageCount : nil, preferences: values)
    }
    func start() { tracker?.start(page: currentPage > 0 ? currentPage : nil, percent: currentProgress) }
    func leave() {
        let committed = curl.session?.committed == true
        if curl.session != nil {
            do { try curl.settleCommitted() } catch { report(error) }
            curl.cancel()
        } else {
            navigator?.pagination.reconcile()
        }
        if initialRestoreLocked, readerTouched, !navigationPending, navigator?.scrollJumpPending != true, notes.jump == nil,
           let event = navigator?.visibleScrollLocation, let model = publication?.model,
           event.locator.withReadingOrderIndex(model.readingOrderIndexOf(event.locator)) != currentLocator {
            do { try acceptLocation(event) } catch { report(error) }
        }
        tracker?.flushAndReset(page: currentPage > 0 ? currentPage : nil, percent: currentProgress, pageCount: pageCount > 0 ? pageCount : nil)
        do { try persist(positionSaved: committed && notes.jump == nil) } catch { report(error) }
        store.requestFlushPendingWrites()
    }
    var canFinishBook: Bool { curl.session == nil && curl.isAtBookEnd }

    func finishBook() {
        guard canFinishBook, notes.jump == nil else { return }
        do {
            try saveReadingPosition(locator: currentLocator, page: currentPage, progress: currentProgress, finished: true)
            resumeIsFinished = true
            notes.clear()
            onCompletion()
        } catch { report(error) }
    }
    func hideChrome() { overlay.hide(); panels.close() }
    func toggleChrome() { overlay.toggle(); if !overlay.isVisible { panels.close() } }
    func toggleContents() { overlay.show(); panels.toggle(.contents) }
    func togglePreferences() { overlay.show(); panels.toggle(.preferences) }
    func touched(_ down: Bool) { if down { readerTouched = true }; selection.pageTouched(down); curl.isSelectingText = selection.isSelecting }
    /// The way on from the last page: nil on every other page, at a note opened from the text, and while a
    /// drag selects words or looks around an enlarged page.
    private var endSwipe: EpubEndSwipe? {
        guard canFinishBook, notes.jump == nil, !selection.isSelecting,
              navigator?.showsEnlargedPage != true else { return nil }
        return epubEndSwipe(continuous: continuousReading, rightToLeft: navigator?.effectiveReadingProgression == .RTL)
    }
    func touched(_ samples: [ReaderPointerSample]) {
        touched(samples.contains(where: \.pressed))
        if endSwipeGesture.receive(samples, onward: { endSwipe }) { finishBook() }
    }
    func touchCancelled() { touched(false); endSwipeGesture.cancel() }
    func tap(x: Float, width: Float) async throws {
        try Task.checkCancellation()
        readerTouched = true
        if continuousReading { toggleChrome(); return }
        switch resolveEpubTapAction(readerTapSide(tapX: x, width: width), navigator?.effectiveReadingProgression ?? .LTR) {
        case .ToggleOverlay: toggleChrome()
        case .Next:
            if canFinishBook { finishBook() }
            else if !curl.isAtBookEnd { try await turn(.Next) }
        case .Previous: try await turn(.Previous)
        }
    }
    private func turn(_ target: PageCurlTarget) async throws {
        // Only curls share the drag/tap mutex. Slides go straight to the
        // navigator, whose moving state rejects overlapping requests.
        if curl.enabled, try await curl.tapTurner.turn(target: target) { return }
        guard let navigator else { return }
        switch target {
        case .Next: _ = try await navigator.goForward(animated: !reduceMotion)
        case .Previous: _ = try await navigator.goBackward(animated: !reduceMotion)
        }
    }
    func seek(_ progress: Float) async throws {
        try Task.checkCancellation()
        currentProgress = Double(progress); readerTouched = true
        guard let publication, let navigator else { return }
        let id = UUID(); navigationID = id; navigationPending = true
        defer { if navigationID == id { navigationPending = false } }
        let value = CoreModel.clamped(Double(progress), 0, 1)
        try await publication.loadProgression(value); try Task.checkCancellation()
        guard navigationID == id, let answer = publication.model.locateProgression(value) else { return }
        _ = try await navigator.go(to: answer, animated: false)
    }
    @discardableResult func navigate(_ link: EpubLink) async throws -> Bool {
        try Task.checkCancellation()
        readerTouched = true
        guard let publication, let navigator else { return false }
        let id = UUID(); navigationID = id; navigationPending = true
        defer { if navigationID == id { navigationPending = false } }
        guard let locator = try await publication.locate(link) else { return false }
        try Task.checkCancellation()
        guard navigationID == id else { return false }
        return try await navigator.go(to: locator, animated: false)
    }
    func selectContents(_ entry: EpubTocEntry) async throws { panels.close(); try await navigate(entry.link) }
    func openLink(_ link: EpubLink, noteContent: String? = nil, sourceHref: String? = nil) {
        guard let navigator else { return }
        linkTask?.cancel(); linkTask = nil
        let endnoteLink = (sourceHref ?? navigator.currentLocation?.href).map { !isSameEpubResource(link.href, $0) } == true ? link : nil
        if let noteContent {
            showFootnote(.init(body: htmlFootnoteToPlainText(noteContent), endnoteLink: endnoteLink))
            return
        }
        // Ordinary anchors still use the publication's note extractor.
        linkTask = perform { [weak self] in
            guard let self, let publication else { return }
            let note = epubFragment(link.href) != nil ? try await publication.footnote(link) : nil
            try Task.checkCancellation()
            if var note {
                note.endnoteLink = endnoteLink
                showFootnote(note)
            } else { try await navigate(link) }
        }
    }
    func showFootnote(_ note: EpubFootnoteContent) { hideChrome(); footnote = note }
    func dismissFootnote() { footnote = nil }
    func goToNote(_ link: EpubLink) async throws {
        footnote = nil
        let undo = currentLocator.map { locator in
            notes.begin(notes.jump.openingNote(epubRemoveFragment(link.href), from: locator, page: currentPage,
                progress: currentProgress))
        }
        var accepted = false
        defer { if !accepted { undo?() } }
        accepted = try await navigate(link)
        guard accepted else { return }
        if let navigator { notes.mark(link, navigator: navigator, tint: preferences.theme.colors.number) }
    }
    func returnFromNote() async throws {
        try Task.checkCancellation()
        guard let jump = notes.jump else { return }
        // A successful request can precede its location. Only locationChanged ends the visit.
        _ = try await navigator?.go(to: jump.locator, animated: false)
    }
    func back() {
        if footnote != nil { dismissFootnote(); return }
        if panels.back() { return }
        if notes.jump != nil && notes.arrived { perform { [weak self] in try await self?.returnFromNote() }; return }
        lifecycle.close()
    }
    func observeStores() async throws {
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask { for try await _ in self.store.isHydratedFlow { try await self.restore() } }
            group.addTask { for try await _ in self.store.progressByItemIdFlow { try await self.restore() } }
            group.addTask { for try await _ in self.store.sessionByItemIdFlow { try await self.restore() } }
            group.addTask { for try await value in self.display.pageNumbers.isVisibleFlow { await self.receivePageNumbers(value) } }
            group.addTask { for try await _ in self.display.pageColor.pickFlow { try await self.receiveDefaultColor() } }
            if let translationSession {
                group.addTask { for try await value in translationSession.current { await self.receiveTranslation(value != nil) } }
            }
            try await group.waitForAll()
        }
        try Task.checkCancellation()
    }
    func receivePageNumbers(_ value: Bool) { pageNumbersVisible = value }
    func receiveDefaultColor() throws { try restore(); navigator?.submitPreferences(preferences) }
    func receiveTranslation(_ shown: Bool) { translationShown = shown; if shown { hideChrome() }; selection.translationShown(shown) }
    @discardableResult func perform(_ work: @escaping @MainActor () async throws -> Void) -> Task<Void, any Error> {
        let id = UUID()
        let task = scope.launch { @MainActor [weak self] in
            guard let self else { return }
            defer { operations[id] = nil }
            try Task.checkCancellation()
            guard acceptsOperations else { throw CancellationError() }
            do { try await work(); try Task.checkCancellation() }
            catch is CancellationError { throw CancellationError() }
            catch { try Task.checkCancellation(); report(error) }
        }
        operations[id] = task
        return task
    }
    func disposeNavigator() {
        do { try curl.settleCommitted() } catch { report(error) }
        navigator?.pagination.dispose()
        acceptsOperations = false
        navigationID = UUID(); navigationPending = false
        let pending = Array(operations.values); operations.removeAll()
        for task in pending { task.cancel() }
        linkTask?.cancel(); linkTask = nil
        curl.cancel(); selection.dispose(); notes.dispose()
        navigator = nil; curl.navigator = nil
    }
    func dispose() { disposeNavigator(); translationSession?.close(); publication?.close(); publication = nil }
}
