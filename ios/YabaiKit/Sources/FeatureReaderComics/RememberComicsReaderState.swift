import CoreCommon
import CoreModel
import FeatureReaderCore
import Foundation

public typealias ComicReaderSleep = @Sendable (Int64) async throws -> Void
public func comicReaderSleep(_ milliseconds: Int64) async throws {
  try await Task.sleep(for: .milliseconds(milliseconds))
}

/// Called once per item, not once per page count. Later lists call syncPageCount on this instance.
@MainActor public func rememberComicsReaderState(
  item: ReadableItem, pageCount: Int, progressStore: any ComicReaderProgressStore,
  preferencesStore: any ComicReaderPreferencesStore, openMode: ReaderOpenMode = .Default
) throws -> ComicsReaderState {
  let count = max(1, pageCount)
  let initial = try resolveComicReaderInitialPosition(
    openMode: openMode, savedPage: progressStore.loadPage(item: item),
    savedResumeAnchorPage: preferencesStore.loadResumeAnchorPage(item: item),
    savedResumeSegment: preferencesStore.loadResumeSegment(item: item),
    savedResumeScrollOffsetRatio: preferencesStore.loadResumeScrollOffsetRatio(item: item), lastPageIndex: count - 1)
  return ComicsReaderState(initialPage: initial.page, pageCount: count,
    initialReaderMode: preferencesStore.loadReaderMode(item: item),
    initialReadingDirection: preferencesStore.loadReadingDirection(item: item),
    initialPageFitMode: preferencesStore.loadPageFitMode(item: item),
    initialSpreadMode: preferencesStore.loadSpreadMode(item: item),
    initialPageTurnStyle: preferencesStore.loadPageTurnStyle(item: item),
    initialSplitWidePages: preferencesStore.loadSplitWidePages(item: item),
    initialResumeAnchorPage: initial.resumeAnchorPage, initialResumeSegment: initial.resumeSegment,
    initialResumeScrollOffsetRatio: initial.resumeScrollOffsetRatio)
}
