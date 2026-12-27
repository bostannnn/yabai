import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import FeatureTranslation
import Foundation
import Synchronization
import Testing
import YabaiUI
@testable import FeatureReaderEPUB

func epubScreenItem(_ id: String = "epub:screen") -> ReadableItem {
    .init(id: id, sourceType: .LOCAL, libraryId: "library", title: "EPUB Edge Test", format: .EPUB)
}
func epubScreenLocator(_ page: Int = 1, href: String = "chapter.xhtml") -> EpubLocator {
    .init(href: href, mediaType: "application/xhtml+xml", locations: .init(progression: Double(page - 1) / 10, position: page, totalProgression: Double(page - 1) / 10))
}
final class EpubScreenStore: ReaderSessionStore {
    let isHydratedFlow = CurrentValueFlow(true)
    let progressByItemIdFlow = CurrentValueFlow<ModelStringMap<ReaderProgressSnapshot>>([:])
    let sessionByItemIdFlow = CurrentValueFlow<ModelStringMap<ReaderSessionSnapshot>>([:])
    let writes = Mutex<[ReaderProgressSnapshot]>([])
    func getProgress(item: ReadableItem) -> ReaderProgressSnapshot? { progressByItemIdFlow.value[item.id] }
    func saveProgress(item: ReadableItem, locator: ReaderLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
        syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64) {
        let value = ReaderProgressSnapshot(itemId: item.id, locatorType: locator.locatorType, page: locator.page,
            cfi: locator.cfi, percent: locator.percent, isFinished: isFinished, syncState: syncState, updatedAtEpochMillis: updatedAtEpochMillis)
        writes.withLock { $0.append(value) }
        var all = progressByItemIdFlow.value; all[item.id] = value; progressByItemIdFlow.set(all)
    }
    func getSession(item: ReadableItem) -> ReaderSessionSnapshot? { sessionByItemIdFlow.value[item.id] }
    func updateSession(itemId: String, pageCount: Int?, preferences: ModelStringMap<String>) {
        var all = sessionByItemIdFlow.value
        var value = all[itemId] ?? ReaderSessionSnapshot(itemId: itemId)
        if let pageCount { value.pageCount = pageCount }
        for (key, v) in preferences { value.preferences[key] = v }
        all[itemId] = value; sessionByItemIdFlow.set(all)
    }
    func requestFlushPendingWrites() {}
    func replaceProgressIfCurrent(expected: ReaderProgressSnapshot, replacement: ReaderProgressSnapshot?) async throws -> Bool { false }
    func clearProgress(itemId: String) {}
    func clearItem(itemId: String) {}
    func restoreItem(itemId: String) {}
}
actor EpubManualClock: ReaderFrameClock {
    var now: Int64 = 0
    var waiters: [UUID: (Int64, CheckedContinuation<Void, any Error>)] = [:]
    func sleep(_ milliseconds: Int64) async throws {
        try Task.checkCancellation()
        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { waiters[id] = (now + milliseconds, $0) }
        } onCancel: { Task { await self.cancel(id) } }
        try Task.checkCancellation()
    }
    private func cancel(_ id: UUID) { waiters.removeValue(forKey: id)?.1.resume(throwing: CancellationError()) }
    func nextFrameNanos() async throws -> Int64 { try await sleep(16); return now * 1_000_000 }
    func advance(_ milliseconds: Int64) {
        now += milliseconds
        let due = waiters.filter { $0.value.0 <= now }
        for (id, value) in due { waiters[id] = nil; value.1.resume() }
    }
    var pending: Int { waiters.count }
    func waiting(for milliseconds: Int64) -> Bool {
        waiters.values.contains { $0.0 == now + milliseconds }
    }
}
@MainActor final class EpubFakePublication: EpubPublicationServing {
    var model = EpubPublicationModel(readingOrder: [.init(href: "chapter.xhtml"), .init(href: "notes.xhtml")],
        tableOfContents: [.init(href: "chapter.xhtml", title: "Chapter One")],
        positionsByReadingOrder: [(1...9).map { epubScreenLocator($0) }, [epubScreenLocator(10, href: "notes.xhtml")]])
    var footnoteHTML: String?
    var footnoteCalls = 0
    var suspendFootnote = false
    var footnoteGate: CheckedContinuation<Void, Never>?
    var requested: [Double] = []
    var gate: CheckedContinuation<Void, Never>?
    var suspendProgression = false
    var progressionAnswer: EpubLocator? = epubScreenLocator(5)
    var closed = false
    func loadProgression(_ progression: Double) async throws {
        requested.append(progression)
        if suspendProgression { await withCheckedContinuation { gate = $0 } }
        try Task.checkCancellation()
        model.progressionLocators.append(.init(progression: progression, locator: progressionAnswer))
    }
    func locate(_ link: EpubLink) async throws -> EpubLocator? { epubScreenLocator(10, href: link.href) }
    func footnote(_ link: EpubLink) async throws -> EpubFootnoteContent? {
        footnoteCalls += 1
        if suspendFootnote { await withCheckedContinuation { footnoteGate = $0 } }
        if let footnoteHTML {
            return extractEpubNoteText(footnoteHTML, targetId: epubFragment(link.href) ?? "").map { .init(body: $0, endnoteLink: link) }
        }
        return .init(body: "12. A note", endnoteLink: link)
    }
    func close() { closed = true }
}
@MainActor final class EpubFakeNavigator: EpubNavigatorDriving {
    var currentLocation: EpubLocator? = epubScreenLocator()
    var visibleScrollLocation: EpubNavigatorLocation?
    var scrollJumpPending = false
    var effectiveReadingProgression = EpubReadingProgression.LTR
    var paginated = true
    let pagination = EpubPagination()
    var measurement: EpubNavigatorLocation?
    func measuredLocation() -> EpubNavigatorLocation? { measurement }
    var onJump: ((EpubLocator) async throws -> Bool)?
    var insets = ReaderFrameInsets()
    var moves: [(EpubLocator, Bool)] = []
    var submitted: [EpubReaderPreferences] = []
    var selected: ReaderTextSelection?
    var clears = 0
    var marked = false
    var snapshots = 0
    var sendChanges = true
    var onTurn: ((PageCurlTarget) async throws -> Bool)?
    var onLocation: ((EpubNavigatorLocation) throws -> Void)?
    func jump(to locator: EpubLocator, animated: Bool) async throws -> Bool {
        try Task.checkCancellation(); moves.append((locator, animated))
        if let onJump { return try await onJump(locator) }
        currentLocation = locator
        if sendChanges {
            let event = EpubNavigatorLocation(locator: locator, page: .init(pageIndex: (locator.locations.position ?? 1) - 1, totalPages: 10), isAtBookEnd: false)
            try onLocation?(event)
        }
        return true
    }
    func turn(_ direction: PageCurlTarget, animated: Bool) async throws -> Bool {
        if let onTurn { return try await onTurn(direction) }
        let position = (currentLocation?.locations.position ?? 1) + (direction == .Next ? 1 : -1)
        return try await jump(to: epubScreenLocator(max(1, position)), animated: animated)
    }
    func submitPreferences(_ preferences: EpubReaderPreferences) { submitted.append(preferences) }
    var columnCount = "1"
    func evaluateScript(_ script: String) async throws -> String? { script == EpubColumnCountScript ? columnCount : "1" }
    func currentSelection() async throws -> ReaderTextSelection? { selected }
    func clearSelection() { selected = nil; clears += 1 }
    func markNote(_ locator: EpubLocator, tint: AppRGBA) { marked = true }
    func unmarkNote() { marked = false }
    func snapshot() async throws -> CGImage? {
        snapshots += 1
        let color = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(data: nil, width: 393, height: 852, bitsPerComponent: 8, bytesPerRow: 0,
            space: color, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        return context.makeImage()
    }
}
@MainActor func epubEventually(_ condition: () async -> Bool) async throws {
    let end = ContinuousClock.now.advanced(by: .seconds(5))
    while !(await condition()) { if ContinuousClock.now > end { throw EpubTestTimeout() }; await Task.yield() }
}
struct EpubTestTimeout: Error {}
@MainActor final class EpubCompletionCount { var count = 0 }
@MainActor final class EpubScreenHarness {
    let scope = ReaderTaskScope(), store = EpubScreenStore(), clock = EpubManualClock()
    let book = EpubFakePublication(), navigator = EpubFakeNavigator()
    let screen: EpubReaderScreenState
    private let finished = EpubCompletionCount()
    var completionRequested: Bool { finished.count > 0 }
    init(recorder: (any JournalReadingSessionRecorder)? = nil, onCompletion: @escaping () -> Void = {}) throws {
        screen = EpubReaderScreenState(item: epubScreenItem(), scope: scope, sessionStore: store,
            journalReadingSessionRecorder: recorder, clock: clock, sleep: { [clock] in try await clock.sleep($0) }, onCompletionRequested: { [finished] in finished.count += 1; onCompletion() })
        try screen.restore(); screen.publication = book; screen.bookProgress = book.model.buildEpubBookProgress()
        screen.configure(window: .init(width: 393, height: 852), safeArea: .init(top: 59, bottom: 34), appBackgroundIsLight: true)
        screen.attach(navigator)
        navigator.onLocation = { [weak screen] in try screen?.acceptLocation($0) }
        try screen.acceptLocation(.init(locator: epubScreenLocator(), page: .init(pageIndex: 0, totalPages: 10), isAtBookEnd: false))
    }
    func close() { screen.dispose(); scope.cancel() }
    func frames(until condition: () -> Bool) async throws {
        let end = ContinuousClock.now.advanced(by: .seconds(5))
        while !condition() {
            if ContinuousClock.now > end { throw EpubTestTimeout() }
            await clock.advance(16)
            for _ in 0..<10 { await Task.yield() }
        }
    }
}
