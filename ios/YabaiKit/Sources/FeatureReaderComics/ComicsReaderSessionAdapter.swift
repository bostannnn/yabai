import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Synchronization

public final class ComicsReaderSessionAdapter: ComicReaderProgressStore, ComicReaderPreferencesStore
{
  private let sessionStore: any ReaderSessionStore
  private let directionPreferencesStore: any ComicReadingDirectionPreferencesStore
  private let readerModePreferencesStore: any ComicReaderModePreferencesStore
  private let scope: TaskScope
  public let isHydratedFlow = CurrentValueFlow(false)
  public let savedPagesFlow = CurrentValueFlow(ModelStringMap<Int>())
  public let savedPreferencesFlow = CurrentValueFlow(
    ModelStringMap<ComicReaderPreferencesSnapshot>())
  public init(
    sessionStore: any ReaderSessionStore,
    directionPreferencesStore: any ComicReadingDirectionPreferencesStore,
    readerModePreferencesStore: any ComicReaderModePreferencesStore, scope: TaskScope
  ) {
    self.sessionStore = sessionStore
    self.directionPreferencesStore = directionPreferencesStore
    self.readerModePreferencesStore = readerModePreferencesStore
    self.scope = scope
    // Main.immediate: seed the StateFlow-derived projections before construction returns.
    refreshHydration()
    refreshPages()
    refreshPreferences()
    watch(sessionStore.isHydratedFlow) { [weak self] in self?.refreshHydration() }
    watch(directionPreferencesStore.isHydratedFlow) { [weak self] in self?.refreshHydration() }
    watch(readerModePreferencesStore.isHydratedFlow) { [weak self] in self?.refreshHydration() }
    watch(sessionStore.progressByItemIdFlow) { [weak self] in
      self?.refreshPages()
      self?.refreshPreferences()
    }
    watch(sessionStore.sessionByItemIdFlow) { [weak self] in self?.refreshPreferences() }
  }
  private func watch<T>(_ flow: CurrentValueFlow<T>, _ update: @escaping @Sendable () -> Void) {
    scope.launch {
      for try await _ in flow {
        try Task.checkCancellation()
        update()
      }
    }
  }
  private func refreshHydration() {
    isHydratedFlow.set(
      sessionStore.isHydratedFlow.value && directionPreferencesStore.isHydratedFlow.value
        && readerModePreferencesStore.isHydratedFlow.value)
  }
  private func refreshPages() {
    savedPagesFlow.set(
      ModelStringMap(
        sessionStore.progressByItemIdFlow.value.compactMap { key, value in
          savedComicReaderPage(progress: value).map { (key, $0) }
        }))
  }
  private func refreshPreferences() {
    let progress = sessionStore.progressByItemIdFlow.value
    savedPreferencesFlow.set(
      ModelStringMap(
        sessionStore.sessionByItemIdFlow.value.compactMap { key, value in
          effectiveComicReaderPreferences(session: value, progress: progress[value.itemId]).map {
            (key, $0)
          }
        }))
  }
  public func loadPage(item: ReadableItem) -> Int? {
    savedComicReaderPage(progress: sessionStore.getProgress(item: item))
  }
  public func isFinished(item: ReadableItem) -> Bool {
    sessionStore.getProgress(item: item)?.isFinished == true
  }
  public func savePage(item: ReadableItem, pageIndex: Int, pageCount: Int, isFinished: Bool) {
    let safe = clamped(pageIndex, 0, max(0, pageCount - 1))
    if let stored = sessionStore.getProgress(item: item), !stored.isExplicitUnreadReset,
      stored.locatorType == .PAGE, stored.page == safe, (stored.isFinished || !isFinished)
    {
      sessionStore.updateSession(item: item, pageCount: max(0, pageCount))
      return
    }
    sessionStore.saveProgress(
      item: item, locator: .init(locatorType: .PAGE, page: safe), isFinished: isFinished,
      syncState: item.sourceType == .LOCAL ? .CLEAN : .DIRTY, pageCount: max(0, pageCount))
  }
  public func flushPendingWrites() async throws { try await sessionStore.flushPendingWrites() }
  public func requestFlushPendingWrites() {
    scope.launch { [sessionStore] in try await sessionStore.flushPendingWrites() }
  }
  public func loadReadingDirection(item: ReadableItem) -> ComicReadingDirection {
    resolveComicReadingDirection(
      item: item,
      itemOverride: restoreComicReadingDirectionOverride(
        session: sessionStore.getSession(item: item)),
      preferences: directionPreferencesStore.preferencesFlow.value)
  }
  public func loadReaderMode(item: ReadableItem) -> ComicReaderMode {
    resolveComicReaderMode(
      item: item,
      itemOverride: restoreComicReaderModeOverride(session: sessionStore.getSession(item: item)),
      preferences: readerModePreferencesStore.preferencesFlow.value)
  }
  public func saveReadingDirection(item: ReadableItem, direction: ComicReadingDirection) {
    let value = normalizeComicItemDirectionOverride(
      item: item, selectedDirection: direction,
      preferences: directionPreferencesStore.preferencesFlow.value)
    sessionStore.updateSession(
      item: item, preferences: [ComicsReadingDirectionKey: value?.rawValue ?? ""])
  }
  public func saveReaderMode(item: ReadableItem, mode: ComicReaderMode) {
    let value = normalizeComicItemModeOverride(
      item: item, selectedMode: mode, preferences: readerModePreferencesStore.preferencesFlow.value)
    sessionStore.updateSession(
      item: item, preferences: [ComicsReaderModeKey: value?.rawValue ?? ""])
  }
  private func resolved(_ item: ReadableItem) -> ComicReaderPreferencesSnapshot {
    let session = sessionStore.getSession(item: item)
    var value =
      effectiveComicReaderPreferences(
        session: session, progress: sessionStore.getProgress(item: item))
      ?? .init(
        readerMode: .paged, readingDirection: .ltr, pageFitMode: .FitPage, spreadMode: .Auto,
        splitWidePages: false, resumeSegment: nil)
    value.readerMode = loadReaderMode(item: item)
    value.readingDirection = loadReadingDirection(item: item)
    return value
  }
  public func observePreferences(item: ReadableItem) -> ModelFlow<ComicReaderPreferencesSnapshot?> {
    ModelFlow { [self] in
      AsyncThrowingStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
        let last = Mutex<ComicReaderPreferencesSnapshot?>(nil)
        let emit: @Sendable () -> Void = {
          let value = self.resolved(item)
          last.withLock { previous in
            if previous != value {
              previous = value
              continuation.yield(value)
            }
          }
        }
        emit()
        let task = self.scope.launch {
          do {
            try await withThrowingTaskGroup(of: Void.self) { group in
              let session = self.sessionStore.sessionByItemIdFlow
              let progress = self.sessionStore.progressByItemIdFlow
              let direction = self.directionPreferencesStore.preferencesFlow
              let mode = self.readerModePreferencesStore.preferencesFlow
              group.addTask {
                for try await _ in session {
                  try Task.checkCancellation()
                  emit()
                }
              }
              group.addTask {
                for try await _ in progress {
                  try Task.checkCancellation()
                  emit()
                }
              }
              group.addTask {
                for try await _ in direction {
                  try Task.checkCancellation()
                  emit()
                }
              }
              group.addTask {
                for try await _ in mode {
                  try Task.checkCancellation()
                  emit()
                }
              }
              try await group.waitForAll()
            }
            continuation.finish()
          } catch { continuation.finish(throwing: error) }
        }
        continuation.onTermination = { _ in task.cancel() }
      }
    }
  }
  public func loadPageFitMode(item: ReadableItem) -> ComicPageFitMode {
    restoreComicReaderPreferences(session: sessionStore.getSession(item: item))?.pageFitMode
      ?? .FitPage
  }
  public func savePageFitMode(item: ReadableItem, fitMode: ComicPageFitMode) {
    sessionStore.updateSession(
      item: item, preferences: buildComicReaderPreferencesPatch(pageFitMode: fitMode))
  }
  public func loadSpreadMode(item: ReadableItem) -> ComicSpreadMode {
    restoreComicReaderPreferences(session: sessionStore.getSession(item: item))?.spreadMode ?? .Auto
  }
  public func saveSpreadMode(item: ReadableItem, spreadMode: ComicSpreadMode) {
    sessionStore.updateSession(
      item: item, preferences: buildComicReaderPreferencesPatch(spreadMode: spreadMode))
  }
  public func loadPageTurnStyle(item: ReadableItem) -> PageTurnStyle {
    restoreComicReaderPreferences(session: sessionStore.getSession(item: item))?.pageTurnStyle
      ?? .Slide
  }
  public func savePageTurnStyle(item: ReadableItem, pageTurnStyle: PageTurnStyle) {
    sessionStore.updateSession(
      item: item, preferences: buildComicReaderPreferencesPatch(pageTurnStyle: pageTurnStyle))
  }
  public func loadSplitWidePages(item: ReadableItem) -> Bool {
    restoreComicReaderPreferences(session: sessionStore.getSession(item: item))?.splitWidePages
      ?? false
  }
  public func saveSplitWidePages(item: ReadableItem, enabled: Bool) {
    sessionStore.updateSession(
      item: item, preferences: buildComicReaderPreferencesPatch(splitWidePages: enabled))
  }
  public func loadResumeAnchorPage(item: ReadableItem) -> Int? {
    effectiveComicReaderPreferences(
      session: sessionStore.getSession(item: item), progress: sessionStore.getProgress(item: item))?
      .resumeAnchorPage
  }
  public func saveResumeAnchorPage(item: ReadableItem, pageIndex: Int?, progressPage: Int?) {
    sessionStore.updateSession(
      item: item,
      preferences: [
        ComicsResumeAnchorPageKey: pageIndex.map { String($0) } ?? "",
        ComicsResumeProgressPageKey: progressPage.map { String($0) } ?? "",
      ])
  }
  public func loadResumeSegment(item: ReadableItem) -> ComicPageSegment? {
    effectiveComicReaderPreferences(
      session: sessionStore.getSession(item: item), progress: sessionStore.getProgress(item: item))?
      .resumeSegment
  }
  public func saveResumeSegment(item: ReadableItem, segment: ComicPageSegment?) {
    sessionStore.updateSession(
      item: item, preferences: [ComicsResumeSegmentKey: segment?.rawValue ?? ""])
  }
  public func loadResumeScrollOffsetRatio(item: ReadableItem) -> Float? {
    effectiveComicReaderPreferences(
      session: sessionStore.getSession(item: item), progress: sessionStore.getProgress(item: item))?
      .resumeScrollOffsetRatio
  }
  public func saveResumeScrollOffsetRatio(item: ReadableItem, ratio: Float?) {
    sessionStore.updateSession(
      item: item,
      preferences: [ComicsResumeScrollOffsetRatioKey: ratio.map(comicPreferenceFloatString) ?? ""])
  }
}
