import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import FeatureTranslation
import Foundation
import Observation
import YabaiUI

@MainActor @Observable final class EpubReaderScreenState {
    let item: ReadableItem
    let scope: ReaderTaskScope
    let clock: any ReaderFrameClock
    let sleep: EpubReaderSleep
    let store: any ReaderSessionStore
    let display: ReaderDisplayPreferences
    let overlay = ReaderOverlayState(initialVisibility: true)
    let panels = EpubReaderPanels()
    let notes: EpubNoteReturnEffects
    let translationSession: TranslationSession?
    let translation: TranslationService?
    let fontsDirectory: URL?
    let urlOpener: EpubExternalURLOpener
    var document = ReaderDocumentState.Loading
    var openingStatus = ReaderOpenStatus.Opening(.Opening)
    var publication: (any EpubPublicationServing)?
    var navigator: (any EpubNavigatorDriving)?
    var preferences = EpubReaderPreferences()
    var bookProgress = EpubBookProgress(pageCount: 0, chapterMarks: [], tocEntries: [])
    var currentLocator: EpubLocator?
    var currentPage = 0
    var pageCount = 0
    var currentProgress = 0.0
    var framePage = EpubResourcePage(pageIndex: -1, totalPages: nil)
    /// The page an automatic turn is bringing in, until the turn settles.
    private(set) var incoming: EpubNavigatorLocation?
    var secondSpreadPage: Int?
    var initialLocator: EpubLocator?
    var initialRestoreLocked = false
    var restoredSessionState = false
    var readerTouched = false
    var positionMovedSinceOpen = false
    // Completion belongs to the place we resume, which can differ from a visible endnote.
    var resumeIsFinished = false
    var pageNumbersVisible: Bool
    var reduceMotion = false
    var landscape = false
    var window = CGSize.zero
    var safeArea = ReaderFrameInsets()
    var openAttempt = 0
    var navigationPending = false
    var translationShown = false
    var footnote: EpubFootnoteContent?
    var restoredProgress: ReaderProgressSnapshot?
    var lastError: String?
    var appBackgroundIsLight = true
    var navigationID = UUID()
    let uri: URL?
    let provider: (@Sendable (ReadableItem) async throws -> URL?)?
    let caches: URL
    let opener: EpubScreenOpener
    let tracker: ReaderActiveSessionTracker?
    let onBack: () -> Void
    let onCompletion: () -> Void
    var linkTask: Task<Void, any Error>?
    @ObservationIgnored var operations: [UUID: Task<Void, any Error>] = [:]
    var acceptsOperations = true
    @ObservationIgnored lazy var lifecycle = ReaderSessionLifecycle(
        onStart: { [weak self] in self?.start() }, onLeave: { [weak self] _ in self?.leave() }, onBack: { [weak self] in self?.onBack() })
    @ObservationIgnored lazy var selection = EpubSelectionFollower(scope: scope, sleep: sleep,
        navigator: { [weak self] in self?.navigator }, language: { [weak self] in self?.publication?.model.metadata.languages.first },
        translation: { [weak self] in self?.selectionTranslation })
    @ObservationIgnored let endSwipeGesture = EpubEndSwipeGesture()
    @ObservationIgnored lazy var curl = EpubPageCurlHost(scope: scope, clock: clock, sleep: sleep)

    init(item: ReadableItem, scope: ReaderTaskScope, sessionStore: any ReaderSessionStore,
         documentUri: URL? = nil, documentUriProvider: (@Sendable (ReadableItem) async throws -> URL?)? = nil,
         cachesDirectory: URL = FileManager.default.temporaryDirectory,
         displayPreferences: ReaderDisplayPreferences = ReaderDisplayPreferences(),
         journalReadingSessionRecorder: (any JournalReadingSessionRecorder)? = nil,
         translation: TranslationService? = nil, fontsDirectory: URL? = nil,
         clock: any ReaderFrameClock = readerUIFrameClock(), sleep: @escaping EpubReaderSleep = epubReaderSleep,
         opener: @escaping EpubScreenOpener = openEpubScreenPublication,
         urlOpener: @escaping EpubExternalURLOpener = epubSystemURLOpener,
         onBack: @escaping () -> Void = {}, onCompletionRequested: @escaping () -> Void = {}) {
        self.item = item; self.scope = scope; store = sessionStore; uri = documentUri; provider = documentUriProvider
        caches = cachesDirectory; display = displayPreferences; self.clock = clock; self.sleep = sleep; self.opener = opener
        self.translation = translation; translationSession = translation.map { TranslationSession(service: $0, scope: scope) }
        self.fontsDirectory = fontsDirectory; self.urlOpener = urlOpener; self.onBack = onBack; onCompletion = onCompletionRequested
        pageNumbersVisible = displayPreferences.pageNumbers.isVisibleFlow.value
        tracker = rememberReaderActiveSessionTracker(item: item, recorder: journalReadingSessionRecorder, scope: scope)
        notes = EpubNoteReturnEffects(scope: scope, sleep: sleep)
    }
    // Publication positions can repeat or skip. Expose the actual screen
    // separately for the walkthrough without changing the spoken slider.
    var pageIdentifier: String {
        guard let locator = currentLocator, let chapter = publication?.model.readingOrderIndexOf(locator),
              let count = framePage.totalPages else { return "epub-page" }
        return "epub-page-\(chapter)-\(framePage.pageIndex)-\(count)"
    }
    var noteReturnLabel: String? {
        guard notes.arrived, let jump = notes.jump, panels.current == nil, footnote == nil, !translationShown else { return nil }
        return epubNoteReturnLabel(jump.page)
    }
    var dockBottom: CGFloat { readerDockBottom(safeArea) }
    var currentHref: String? { currentLocator.map { epubRemoveFragment($0.href) } }
    var currentChapter: ReaderChapterPosition? { bookProgress.tocEntries.epubReaderChapterPosition(currentProgress: currentProgress, currentHref: currentHref) }
    var selectionTranslation: EpubSelectionTranslation? {
        translationSession.map { epubSelectionTranslation(session: $0, state: translation?.state.value,
            isOpen: translationShown, hideChrome: { [weak self] in self?.hideChrome() }) }
    }
    var automaticLayout: EpubReaderLayoutMode {
        // Split-view iPads with phone-size windows also need a single readable column.
        defaultEpubLayoutMode(landscape && (window.height >= 600 || publication?.model.metadata.layout == .FIXED))
    }
    var reflowablePages: Bool {
        guard let publication else { return false }
        return preferences.layoutMode != .Scroll && publication.model.metadata.layout != .FIXED
    }
    var sideStrip: Float {
        epubSpreadSideStrip(usesSpreadMargins: usesEpubSpreadMargins(
            isReflowableSpread: publication?.model.isEpubReflowableSpread(preferences.layoutMode) ?? false,
            windowWidthDp: Int(window.width)), pageMargins: preferences.typographyMode == .Custom ? preferences.pageMargins : nil)
    }
    var continuousReading: Bool {
        guard preferences.layoutMode == .Scroll, let model = publication?.model else { return false }
        return model.metadata.layout != .FIXED
    }
    /// The way back from a note takes the page line's place.
    var showsPageFrame: Bool { pageNumbersVisible && !continuousReading && !(reflowablePages && noteReturnLabel != nil) }

    var contentInsets: ReaderFrameInsets {
        if reflowablePages {
            return ReaderFrameInsets(top: safeArea.top + (landscape ? 18 : 20), bottom: max(44, safeArea.bottom + 28),
                                     leading: safeArea.leading + CGFloat(sideStrip), trailing: safeArea.trailing + CGFloat(sideStrip))
        }
        return continuousReading ? safeArea : epubPhoneContentInsets(safeArea: safeArea, landscape: landscape, sideStrip: sideStrip)
    }
    func restore() throws {
        guard store.isHydratedFlow.value, display.pageColor.pickFlow.value.isLoaded else { return }
        if !initialRestoreLocked {
            restoredProgress = store.progressByItemIdFlow.value[item.id]
            let session = store.sessionByItemIdFlow.value[item.id]
            let locator = restoredProgress?.toReadiumLocator()
            pageCount = session?.pageCount ?? pageCount
            currentPage = restoredProgress?.page ?? locator?.locations.position ?? currentPage
            currentProgress = restoredProgress?.percent ?? locator?.locations.totalProgression ?? locator?.locations.progression ?? currentProgress
            currentLocator = locator
            if !restoredSessionState {
                preferences = try restoreEpubPreferences(session)
                let color = resolveRestoredPageColor(restoredPreferences: preferences, rawPreferences: session?.preferences ?? [:],
                    defaultColor: defaultEpubPageColor(lastPicked: display.pageColor.pickFlow.value.name, appBackgroundIsLight: appBackgroundIsLight))
                preferences.theme = color.color; preferences.themeOverride = color.isBookOwn
                if !preferences.layoutModeOverride { preferences.layoutMode = automaticLayout }
                restoredSessionState = true
            }
        }
        if !preferences.themeOverride {
            preferences.theme = defaultEpubPageColor(lastPicked: display.pageColor.pickFlow.value.name, appBackgroundIsLight: appBackgroundIsLight)
        }
    }
    func open() async throws {
        acceptsOperations = true
        for try await hydrated in store.isHydratedFlow { if hydrated { break } }
        for try await pick in display.pageColor.pickFlow { if pick.isLoaded { break } }
        try Task.checkCancellation(); try restore()
        document = .Loading
        openingStatus = .Opening(document.openingStep(item: item))
        document = try await readerDocument(item: item, documentUri: uri, documentUriProvider: provider)
        try Task.checkCancellation()
        guard case .Ready(let url) = document else {
            if case .Failed(let failure) = document { openingStatus = .Failed(failure) }
            return
        }
        openingStatus = .Opening(document.openingStep(item: item))
        do {
            switch try await opener(caches, item, url) {
            case .Loading: break
            case .Error(let failure): openingStatus = .Failed(failure)
            case .Ready(let opened):
                do {
                    try Task.checkCancellation()
                    publication?.close(); publication = opened
                    if !preferences.layoutModeOverride { preferences.layoutMode = automaticLayout }
                    if continuousReading { hideChrome() }
                    bookProgress = opened.model.buildEpubBookProgress()
                    if bookProgress.pageCount > 0 { pageCount = bookProgress.pageCount }
                    openingStatus = .Opening(.FindingPage)
                    initialLocator = try await restoredLocator(opened)
                    #if canImport(ReadiumNavigator)
                    if let native = opened as? EpubReadiumPublication { attach(try ReadiumEpubNavigatorDriver(publication: native, screen: self)) }
                    #endif
                    persistPreferences()
                } catch { opened.close(); publication = nil; throw error }
            }
        } catch is CancellationError { throw CancellationError() }
        catch { try Task.checkCancellation(); lastError = String(describing: error); openingStatus = .Failed(.NotReadable) }
    }
    func restoredLocator(_ opened: any EpubPublicationServing) async throws -> EpubLocator? {
        if let saved = restoredProgress?.toReadiumLocator(), let resolved = opened.model.resolveEpubRestoredLocator(saved) { return resolved }
        if let start = restoredProgress?.toReadingOrderStartLocator(opened.model) { return start }
        guard let progress = restoredProgress?.percent else { return nil }
        try await opened.loadProgression(CoreModel.clamped(progress, 0, 1)); try Task.checkCancellation()
        return restoredProgress?.toProgressionFallbackLocator(opened.model)
    }
    func attach(_ driver: any EpubNavigatorDriving) {
        acceptsOperations = true
        navigator?.pagination.dispose()
        navigator = driver; driver.insets = contentInsets; driver.submitPreferences(preferences)
        driver.pagination.attach(self)
        curl.navigator = driver; updateCurl()
    }
    func acceptLocation(_ event: EpubNavigatorLocation, restoring: Bool = false, snapBack: Bool = false) throws {
        guard let model = publication?.model else { return }
        if let turn = curl.session {
            // Readium moves behind the covering image. Wake the snapshot waiter, but
            // publish only the final measurement when the cover comes off.
            if turn.settleLocation == nil {
                let page = currentPage, moved = positionMovedSinceOpen
                turn.settleLocation = { [weak self, origin = turn.origin] location, committed in
                    guard let self else { return }
                    incoming = nil
                    currentPage = page
                    positionMovedSinceOpen = moved
                    guard let location else { return }
                    let returned = !committed && navigator?.pagination.shows(origin, in: location) == true
                    try acceptLocation(location, snapBack: returned)
                }
                positionMovedSinceOpen = false
            }
            turn.preview = event
            // Automatic turns show the incoming folio during the animation. Do
            // not let a leave flush pair that number with the preceding locator.
            if turn.automatic {
                incoming = event
                currentPage = event.locator.locations.position ?? model.readingOrderPositionFor(event.locator) ?? event.page.pageIndex + 1
            }
            curl.signalPageChange()
            return
        }
        let locator = event.locator.withReadingOrderIndex(model.readingOrderIndexOf(event.locator))
        let canSave = initialRestoreLocked && !restoring
        // A restored viewport can report the same location again once layout settles.
        // Accessibility navigation can reach a different locator without a touch.
        let passiveEndRepeat = !readerTouched && event.isAtBookEnd && currentLocator == locator
        initialRestoreLocked = true; openingStatus = .Open; incoming = nil; currentLocator = locator; framePage = event.page
        pageCount = bookProgress.pageCount > 0 ? bookProgress.pageCount : model.readingOrder.count
        let page = locator.locations.position ?? model.readingOrderPositionFor(locator) ?? event.page.pageIndex + 1
        if page > 0 { currentPage = page }
        if readerTouched && !snapBack { positionMovedSinceOpen = true }
        secondSpreadPage = event.page.totalPages == nil ? nil : model.epubSecondSpreadPage(
            locator: locator, resourcePage: event.page, resourcePositions: bookProgress.resourcePositions)
        currentProgress = CoreModel.clamped(locator.locations.totalProgression ?? locator.locations.progression
            ?? (pageCount > 0 ? Double(page) / Double(pageCount) : currentProgress), 0, 1)
        curl.onPageChanged(isAtBookStart: event.page.pageIndex == 0 && model.readingOrderIndexOf(locator) == 0, isAtBookEnd: event.isAtBookEnd)
        if snapBack { return }
        notes.locationChanged(currentHref)
        guard canSave else {
            resumeIsFinished = restoredProgress?.isFinished ?? false
            return
        }
        guard notes.jump == nil, !passiveEndRepeat else { return }
        // The last page is there to be read. Finished opens on the turn after it (finishBook).
        if event.isAtBookEnd || positionMovedSinceOpen {
            resumeIsFinished = event.isAtBookEnd
            try saveReadingPosition(locator: locator, page: page, progress: currentProgress, finished: resumeIsFinished)
        }
    }
    func retry() {
        disposeNavigator(); publication?.close(); publication = nil
        initialRestoreLocked = false
        readerTouched = false
        positionMovedSinceOpen = false
        openAttempt += 1
    }
    func report(_ error: any Error) { if !(error is CancellationError) { lastError = String(describing: error) } }
}
