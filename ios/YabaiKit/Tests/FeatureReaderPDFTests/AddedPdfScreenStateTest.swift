import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Synchronization
import Testing
@testable import FeatureReaderPDF

@MainActor struct AddedPdfScreenStateTest {
  @Test("Added: saved page restores once, finished and StartFromBeginning reopen at zero")
  func addedRestoreVariants() {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    for (finished, mode, expected) in [(false, ReaderOpenMode.Default, 3), (true, .Default, 0), (false, .StartFromBeginning, 0)] {
      let store = PdfStore(saved: .init(itemId: pdfItem().id, locatorType: .PAGE, page: 3, isFinished: finished))
      let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store, openMode: mode)
      screen.installInfo(.Ready(pageCount: 6))
      #expect(screen.initialRestoreCompleted && screen.currentPageIndex == expected)
      #expect(!screen.userNavigated && store.writes.withLock { $0.isEmpty })
      store.progressByItemIdFlow.set([pdfItem().id: .init(itemId: pdfItem().id, locatorType: .PAGE, page: 5)])
      screen.restoreIfReady(); #expect(screen.currentPageIndex == expected)
    }
  }
  @Test("Added: restore waits for hydration and page count; user navigation skips restore")
  func addedRestoreGuards() {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let store = PdfStore(hydrated: false, saved: .init(itemId: pdfItem().id, locatorType: .PAGE, page: 4))
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store)
    screen.restoreIfReady(); #expect(!screen.initialRestoreCompleted)
    screen.installInfo(.Ready(pageCount: 6)); #expect(!screen.initialRestoreCompleted)
    screen.navigateToPage(2); #expect(screen.userNavigated)
    #expect(store.writes.withLock { $0.isEmpty })
    store.isHydratedFlow.set(true); screen.restoreIfReady()
    #expect(screen.initialRestoreCompleted && screen.currentPageIndex == 2)
    #expect(store.writes.withLock { $0.last?.page } == 2)
    let noPages = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store)
    noPages.restoreIfReady(); #expect(!noPages.initialRestoreCompleted)
    noPages.installInfo(.Ready(pageCount: 6)); #expect(noPages.initialRestoreCompleted)
  }
  @Test("Added: store collectors drive delayed hydration and global page number preference")
  func addedCollectors() async throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let store = PdfStore(hydrated: false, saved: .init(itemId: pdfItem().id, locatorType: .PAGE, page: 2))
    let preferences = InMemoryReaderPageNumberPreferencesStore()
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store, pageNumberPreferences: preferences)
    screen.installInfo(.Ready(pageCount: 5))
    let task = Task { try await screen.observeStores() }; defer { task.cancel() }
    store.isHydratedFlow.set(true)
    try await pdfEventually { screen.initialRestoreCompleted }
    #expect(screen.currentPageIndex == 2 && store.writes.withLock { $0.isEmpty })
    preferences.setVisible(visible: false)
    try await pdfEventually { !screen.pageNumbersVisible }
  }
  @Test("Added: save guards, clamping, percent and LOCAL CLEAN versus remote DIRTY")
  func addedSave() {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    for source in [SourceType.LOCAL, .KAVITA] {
      let store = PdfStore()
      let actual = PdfReaderScreenState(item: pdfItem(source), scope: scope, sessionStore: store)
      actual.persist(); #expect(store.writes.withLock { $0.isEmpty })
      actual.installInfo(.Ready(pageCount: 4)); actual.persist()
      actual.navigateToPage(0); #expect(store.writes.withLock { $0.isEmpty })
      actual.navigateToPage(2)
      #expect(store.writes.withLock { $0.last?.percent } == 0.75)
      #expect(store.writes.withLock { $0.last?.syncState } == (source == .LOCAL ? .CLEAN : .DIRTY))
      actual.navigateToPage(999); #expect(actual.currentPageIndex == 3)
      actual.navigateToPage(-99); #expect(actual.currentPageIndex == 0)
    }
  }
  @Test("Added: Next saves Finish and keeps timing through a turn back until leave")
  func addedFinish() async throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let store = PdfStore(), recorder = PdfRecorder()
    var completions = 0
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store,
      journalReadingSessionRecorder: recorder, onCompletionRequested: {
        #expect(store.writes.withLock { $0.last?.isFinished } == true)
        #expect(store.flushes.withLock { $0 } == 1); completions += 1
      })
    screen.installInfo(.Ready(pageCount: 2)); screen.navigateNext()
    try await Task.sleep(for: .milliseconds(5))
    screen.navigateNext()
    #expect(screen.currentPageIndex == 1 && completions == 1)
    #expect(store.writes.withLock { $0.last?.percent } == 1)
    screen.navigatePrevious()
    try await Task.sleep(for: .milliseconds(5))
    #expect(recorder.inputs.withLock { $0.isEmpty })
    screen.leave()
    try await pdfEventually { recorder.inputs.withLock { $0.count } == 1 }
    let record = try #require(recorder.inputs.withLock { $0.first })
    #expect(record.fromPage == 1 && record.toPage == 1)
    #expect(record.endedAtEpochMillis - record.startedAtEpochMillis >= 10)
  }
  @Test("Added: lifecycle leave flushes tracker and saves current position; unopened leaves never save")
  func addedLeave() async throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let store = PdfStore(), recorder = PdfRecorder()
    var backs = 0
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store,
      journalReadingSessionRecorder: recorder, onBack: { backs += 1 })
    screen.lifecycle.appear(); screen.leave()
    #expect(store.writes.withLock { $0.isEmpty } && recorder.inputs.withLock { $0.isEmpty })
    screen.installInfo(.Ready(pageCount: 8)); screen.navigateToPage(3)
    try await Task.sleep(for: .milliseconds(5))
    screen.lifecycle.close()
    #expect(backs == 1 && store.writes.withLock { $0.count } == 2)
    #expect(store.writes.withLock { $0.last?.percent } == 0.5)
    try await pdfEventually { recorder.inputs.withLock { $0.count } == 1 }
  }
  @Test("Added: opening holds for first render, same-page rerender failure retains image")
  func addedOpeningAndFailedRerender() throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope)
    screen.installInfo(.Ready(pageCount: 3))
    #expect(screen.openingStatus == .Opening(.Opening))
    screen.acceptRender(.Error("Unable to open this PDF."), targetPage: 0)
    #expect(screen.openingStatus == .Failed(.PdfUnreadable))
    let image = try pdfImage()
    screen.acceptRender(.Ready(.init(bitmap: image, pageIndex: 0)), targetPage: 0)
    #expect(screen.firstPageShown && screen.openingStatus == .Open)
    screen.acceptRender(.Error("Unable to open this PDF."), targetPage: 0)
    #expect(screen.page.ready?.bitmap === image)
    screen.navigateNext(); screen.acceptRender(.Error("Unable to open this PDF."), targetPage: 1)
    #expect(screen.page == .Error("Unable to open this PDF.") && screen.openingStatus == .Open)
    screen.installInfo(.Error(.NoPdfPages)); #expect(screen.openingStatus == .Failed(.NoPdfPages))
  }
  @Test("Added: Try again calls provider again and resets document-keyed restore state")
  func addedRetry() async throws {
    let count = Mutex(0), scope = ReaderTaskScope(); defer { scope.cancel() }
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, documentUriProvider: { _ in
      count.withLock { $0 += 1 }; return URL(fileURLWithPath: "/tmp/pdf-reader-state.pdf")
    }, inspector: { _, _ in .Ready(pageCount: 4) })
    try await screen.loadDocument(); try await screen.inspect()
    screen.navigateToPage(2); screen.retry()
    try await screen.loadDocument(); try await screen.inspect()
    #expect(count.withLock { $0 } == 2 && screen.openAttempt == 1)
    #expect(screen.currentPageIndex == 0 && !screen.userNavigated && screen.initialRestoreCompleted)
  }
  @Test("Added: debounced requests wait 180 ms, only grow, and reset per page")
  func addedRenderDebounce() async throws {
    let sleeps = Mutex<[Int64]>([]), scope = ReaderTaskScope(); defer { scope.cancel() }
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sleep: { delay in sleeps.withLock { $0.append(delay) } })
    screen.installInfo(.Ready(pageCount: 3))
    screen.acceptRender(.Ready(.init(bitmap: try pdfImage(), pageIndex: 0)), targetPage: 0)
    screen.configureViewport(size: .init(width: 393, height: 852), landscape: false, displayScale: 3)
    let viewport = try #require(screen.viewport)
    try await screen.requestRender(); #expect(screen.renderLongEdgePx == 2200)
    viewport.zoomTo(targetScale: 2, focalPoint: .zero, resetOffsetAtMinimum: false)
    try await screen.requestRender(); #expect(screen.renderLongEdgePx == 3200)
    viewport.zoomTo(targetScale: 5, focalPoint: .zero, resetOffsetAtMinimum: false)
    try await screen.requestRender(); #expect(screen.renderLongEdgePx == 4096)
    viewport.reset(); try await screen.requestRender(); #expect(screen.renderLongEdgePx == 4096)
    #expect(sleeps.withLock { $0 } == [180, 180, 180, 180])
    screen.navigateNext(); #expect(screen.renderLongEdgePx == 2200)
  }
}
