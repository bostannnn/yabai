import CoreGraphics
import FeatureReaderCore
import Foundation
import Observation

@MainActor @Observable final class EpubPageCurlSession: PageCurlDrag {
    let turn: PageCurlTurn
    let grab: ReaderOffset
    let current: CGImage
    let origin: EpubLocator
    var frames: PageCurlFrames?
    var moved = false
    var automatic = false
    var request: PageCurlDragRequest?
    var committed = false
    var layoutGeneration: UUID?
    var preview: EpubNavigatorLocation?
    @ObservationIgnored var settleLocation: ((EpubNavigatorLocation?, Bool) throws -> Void)?
    var preparation: Task<Void, any Error>?
    init(turn: PageCurlTurn, grab: ReaderOffset, current: CGImage, origin: EpubLocator) {
        self.turn = turn; self.grab = grab; self.current = current; self.origin = origin
    }
    func awaitReady() async throws -> Bool { try await preparation?.value; try Task.checkCancellation(); return frames != nil }
    // The controller calls onTurnSettled only after the animation. Use its
    // release calculation even when the finger lifted before the snapshot.
    func recordCommit() {
        guard frames != nil else { return }
        if automatic { committed = true; return }
        guard let request else { return }
        let release = request.sample.value
        guard release.released else { return }
        let edge = turn.edgeForFinger(grab: grab, start: request.start, finger: release.finger)
        committed = shouldCommitPageCurl(progress: turn.commitProgress(grab: grab, edge: edge),
            velocity: turn.commitVelocity(horizontalVelocity: release.horizontalVelocity))
    }
}
@MainActor @Observable final class EpubPageCurlHost {
    // Each queued controller job inherits its own request, even if a second
    // gesture replaces machine.request before the first job starts.
    @TaskLocal private static var dragRequest: PageCurlDragRequest?
    var navigator: (any EpubNavigatorDriving)? {
        didSet { if navigator !== oldValue { session = nil } }
    }
    var enabled = false
    var twoPageSpread = false
    var rightToLeft = false
    var isSelectingText = false
    var bounds = ReaderIntRect(left: 0, top: 0, right: 0, bottom: 0)
    private(set) var showsTwoColumns: Bool?
    private(set) var isAtBookStart = false
    private(set) var isAtBookEnd = false
    private(set) var session: EpubPageCurlSession?
    let state: PageCurlState
    let tapTurner = PageCurlTapTurner()
    private let scope: ReaderTaskScope
    private let clock: any ReaderFrameClock
    private let sleep: EpubReaderSleep
    private var pageChanges = 0
    private var tapAnimation: Task<Void, any Error>?
    @ObservationIgnored private var watchers: [UUID: AsyncStream<Int>.Continuation] = [:]
    @ObservationIgnored lazy var controller = PageCurlDragController(state: state, gestureScope: scope, turner: tapTurner,
        startTurn: { [weak self] target, point in try await self?.start(target: target, touchY: point.y) },
        onTurnSettled: { [weak self] drag, committed in
            if let turn = drag as? EpubPageCurlSession { try await self?.finish(turn, committed: committed) }
        }, onTurnEnded: { [weak self] _ in self?.session = nil })
    @ObservationIgnored lazy var machine = PageCurlDragGestureMachine(yieldToLongPress: true,
        isBusy: { [weak self] in self?.tapTurner.isBusy ?? false },
        canStartTurn: { [weak self] in self?.canTurn($0) ?? false },
        isSelectingText: { [weak self] in self?.isSelectingText ?? false },
        onRequest: { [weak self] request in
            Self.$dragRequest.withValue(request) { self?.controller.submit(request) }
        },
        onCancelRequest: { [weak self] in self?.controller.cancelCurrent() })
    init(scope: ReaderTaskScope, clock: any ReaderFrameClock, sleep: @escaping EpubReaderSleep) {
        self.scope = scope; self.clock = clock; self.sleep = sleep; state = PageCurlState(frameClock: clock)
        tapTurner.turnHandler = { [weak self] in try await self?.tap($0) ?? false }
    }
    func onPageChanged(isAtBookStart: Bool, isAtBookEnd: Bool) {
        self.isAtBookStart = isAtBookStart; self.isAtBookEnd = isAtBookEnd
        signalPageChange()
    }
    func signalPageChange() {
        pageChanges &+= 1
        for watcher in watchers.values { watcher.yield(pageChanges) }
    }
    func refreshColumns() async throws {
        if let columns = try await navigator?.evaluateScript(EpubColumnCountScript) {
            showsTwoColumns = columns.trimmingCharacters(in: CharacterSet(charactersIn: "\" ")) == "2"
        }
    }
    /// Slide and Curl share the same CSS columns. The virtual page belongs only to the last spread.
    func secondColumnBlank(_ page: EpubResourcePage) async throws -> Bool {
        try await refreshColumns()
        if showsTwoColumns == false { return true }
        guard let total = page.totalPages, page.pageIndex == total - 1 else { return false }
        let blank = try await navigator?.evaluateScript(EpubSecondColumnBlankScript)
        return blank == "true" || blank == "1"
    }
    func canTurn(_ target: PageCurlTarget) -> Bool {
        navigator != nil && !bounds.isEmpty && (target == .Next ? !isAtBookEnd : !isAtBookStart)
    }
    private func awaitPageChange(_ before: Int) async throws -> Bool {
        let id = UUID(), pair = AsyncStream<Int>.makeStream()
        let needsLocation = pageChanges == before
        if needsLocation { watchers[id] = pair.continuation }
        defer { watchers[id] = nil; pair.continuation.finish() }
        // One deadline for the location AND its following frame, even when the
        // location arrived synchronously during goForward/goBackward.
        let ready = try await withThrowingTaskGroup(of: Bool.self) { group in
            defer { group.cancelAll() }
            group.addTask { [clock] in
                if needsLocation {
                    var events = pair.stream.makeAsyncIterator()
                    guard await events.next() != nil else { return false }
                }
                try Task.checkCancellation()
                _ = try await clock.nextFrameNanos()
                try Task.checkCancellation()
                return true
            }
            group.addTask { [sleep] in try await sleep(EpubPageChangeTimeoutMillis); return false }
            return try await group.next() ?? false
        }
        try Task.checkCancellation()
        return ready
    }
    func moveAndAwait(_ target: PageCurlTarget, onMoved: () -> Void) async throws -> Bool {
        guard let navigator else { return false }
        let before = pageChanges
        let moved = target == .Next ? try await navigator.goForward(animated: false) : try await navigator.goBackward(animated: false)
        if moved { onMoved() }
        try Task.checkCancellation()
        return moved ? try await awaitPageChange(before) : false
    }
    func restore(_ locator: EpubLocator) async throws {
        guard let navigator else { return }
        let before = pageChanges
        if try await navigator.go(to: locator, animated: false) { _ = try await awaitPageChange(before) }
    }
    func start(target: PageCurlTarget, touchY: Float?) async throws -> EpubPageCurlSession? {
        guard enabled, session == nil, canTurn(target), let navigator, let origin = navigator.currentLocation,
              let turn = resolveEpubPageCurlTurn(bounds, twoPageSpread: showsTwoColumns ?? twoPageSpread,
                rightToLeft: rightToLeft, target: target), let image = try await navigator.snapshot() else { return nil }
        try Task.checkCancellation()
        guard self.navigator === navigator else { return nil }
        let grab: ReaderOffset
        if let touchY { grab = try turn.grabPoint(touchY: touchY) }
        else { grab = try turn.sheet.grabPoint(y: turn.sheet.top + (turn.sheet.bottom - turn.sheet.top) * PageCurlTapGrabFraction) }
        let started = EpubPageCurlSession(turn: turn, grab: grab, current: image, origin: origin)
        started.automatic = touchY == nil
        started.request = Self.dragRequest
        started.layoutGeneration = navigator.pagination.layoutGeneration
        session = started
        started.preparation = scope.launch { @MainActor [weak self, weak started] in
            guard let self, let started else { return }
            _ = try await clock.nextFrameNanos()
            guard self.navigator === navigator else { return }
            let ready = try await moveAndAwait(target) { started.moved = true }
            if ready, let adjacent = try await navigator.snapshot() {
                try Task.checkCancellation()
                started.frames = pageCurlFrames(turn: turn, currentPage: image, adjacentPage: adjacent)
                started.recordCommit()
            }
        }
        return started
    }
    func finish(_ turn: EpubPageCurlSession, committed: Bool) async throws {
        // A cancelled preparation still records whether Readium accepted the move.
        _ = await turn.preparation?.result
        guard session === turn else { return }
        if turn.moved && !committed {
            turn.committed = false
            // Never mistake the adjacent snapshot for a return measurement
            // when Readium refuses or times out restoring the origin.
            if navigator?.pagination.layoutGeneration == turn.layoutGeneration {
                turn.preview = nil
            } else {
                turn.preview = navigator?.pagination.visible
            }
            try await restore(turn.origin)
        }
        guard session === turn else { return }
        try settle(turn, committed: committed && turn.moved && turn.frames != nil)
    }
    func settleCommitted() throws {
        guard let turn = session, turn.committed else { return }
        try settle(turn, committed: true)
    }
    private func settle(_ turn: EpubPageCurlSession, committed: Bool) throws {
        session = nil
        try turn.settleLocation?(turn.preview, committed)
    }
    private func tap(_ target: PageCurlTarget) async throws -> Bool {
        guard enabled else { return false }
        guard session == nil, let started = try await start(target: target, touchY: nil) else { return true }
        var committed = false
        do {
            if try await started.awaitReady() {
                let animation = scope.launch { @MainActor [state] in
                    state.snapTo(started.turn.restingEdge(grab: started.grab))
                    try await state.animateAlong(durationMillis: PageCurlTapTurnDurationMillis) { started.turn.automaticTurnEdge(grab: started.grab, fraction: $0) }
                }
                tapAnimation = animation
                defer { tapAnimation = nil }
                try await withTaskCancellationHandler { try await animation.value } onCancel: { animation.cancel() }
                try Task.checkCancellation()
                committed = true
            }
        } catch {
            started.preparation?.cancel()
            let cleanup = Task { @MainActor in try await self.finish(started, committed: false) }
            _ = await cleanup.result; session = nil; state.reset(); throw error
        }
        try await finish(started, committed: committed); session = nil; state.reset()
        return true
    }
    func receive(_ samples: [ReaderPointerSample]) -> Bool {
        machine.enabled = enabled; machine.rightToLeft = rightToLeft
        let consumed = machine.receive(samples)
        if !machine.yielded, let session, let request = machine.request, session.request === request,
           request.sample.value.released { session.recordCommit() }
        return consumed
    }
    func cancel() { tapAnimation?.cancel(); session?.preparation?.cancel(); machine.cancel(); controller.dispose() }
}
