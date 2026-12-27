import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Observation

public struct ComicPageSpec: Hashable, Sendable, ModelCopying {
  public var id: String
  public var pageIndex: Int
  public var contentDescription: String
  public init(id: String, pageIndex: Int, contentDescription: String) {
    self.id = id
    self.pageIndex = pageIndex
    self.contentDescription = contentDescription
  }
  public static func == (a: Self, b: Self) -> Bool {
    textEquals(a.id, b.id) && a.pageIndex == b.pageIndex
      && textEquals(a.contentDescription, b.contentDescription)
  }
  public func hash(into h: inout Hasher) {
    h.combine(textKey(id))
    h.combine(pageIndex)
    h.combine(textKey(contentDescription))
  }
}
public struct ComicPageMetadata: Hashable, Sendable, ModelCopying {
  public var width: Int
  public var height: Int
  public init(width: Int, height: Int) {
    self.width = width
    self.height = height
  }
  public var aspectRatio: Float { height > 0 ? Float(width) / Float(height) : 1 }
  public static let DefaultWidePageAspectRatioThreshold: Float = 1.15
  public func isWide(threshold: Float = DefaultWidePageAspectRatioThreshold) -> Bool {
    width > 0 && height > 0 && aspectRatio >= threshold
  }
}
public enum ComicReaderError: Error {
  case invalidArgument(String)
  case imageAllocation, invalidSavedState
}
public struct ComicPagePreviewOptions: Hashable, Sendable {
  public let targetLongEdge: Int
  public let maxPixelCount: Int
  public init(targetLongEdge: Int = 220, maxPixelCount: Int = 90_000) throws {
    guard targetLongEdge > 0 else {
      throw ComicReaderError.invalidArgument("targetLongEdge must be > 0")
    }
    guard maxPixelCount > 0 else {
      throw ComicReaderError.invalidArgument("maxPixelCount must be > 0")
    }
    self.targetLongEdge = targetLongEdge
    self.maxPixelCount = maxPixelCount
  }
  private init(validLongEdge: Int, pixels: Int) {
    targetLongEdge = validLongEdge
    maxPixelCount = pixels
  }
  public static let `default` = Self(validLongEdge: 220, pixels: 90_000)
  static let strip = Self(validLongEdge: 520, pixels: 320_000)
}
public enum ComicPageLoadResult: Hashable, Sendable {
  case success(CGImage)
  case failure(String)
  public var image: CGImage? { if case .success(let image) = self { image } else { nil } }
  public static func == (a: Self, b: Self) -> Bool {
    switch (a, b) {
    case (.success(let x), .success(let y)): x === y
    case (.failure(let x), .failure(let y)): textEquals(x, y)
    default: false
    }
  }
  public func hash(into h: inout Hasher) {
    switch self {
    case .success(let x):
      h.combine(0)
      h.combine(ObjectIdentifier(x))
    case .failure(let x):
      h.combine(1)
      h.combine(textKey(x))
    }
  }
}
public enum ComicPagePreviewResult: Hashable, Sendable {
  case success(CGImage)
  case unavailable
  public var image: CGImage? { if case .success(let image) = self { image } else { nil } }
  public static func == (a: Self, b: Self) -> Bool {
    switch (a, b) {
    case (.success(let x), .success(let y)): x === y
    case (.unavailable, .unavailable): true
    default: false
    }
  }
  public func hash(into h: inout Hasher) {
    switch self {
    case .success(let x):
      h.combine(0)
      h.combine(ObjectIdentifier(x))
    case .unavailable: h.combine(1)
    }
  }
}
public enum ComicPageLoadPriority: Sendable { case Visible, Prefetch }
public enum ComicPagesUnavailableKind: Sendable {
  case Loading, FileGone, NoPages, Unsupported, NotConnected, Unavailable
}
public enum ComicPageFitMode: String, CaseIterable, Hashable, Sendable {
  case FitPage, FitWidth, FitHeight
  public var label: String {
    switch self {
    case .FitPage: "Fit screen"
    case .FitWidth: "Fit width"
    case .FitHeight: "Fit height"
    }
  }
}
public enum ComicSpreadMode: String, CaseIterable, Hashable, Sendable {
  case Auto, Single, Double
  public var label: String { self == .Double ? "Spread" : rawValue }
}
public struct ComicPagesUnavailableDiagnostic: Hashable, Sendable, ModelCopying {
  public var title: String
  public var detail: String
  public var kind: ComicPagesUnavailableKind
  public init(title: String, detail: String, kind: ComicPagesUnavailableKind = .Unavailable) {
    self.title = title
    self.detail = detail
    self.kind = kind
  }
  public static func == (a: Self, b: Self) -> Bool {
    textEquals(a.title, b.title) && textEquals(a.detail, b.detail) && a.kind == b.kind
  }
  public func hash(into h: inout Hasher) {
    h.combine(textKey(title))
    h.combine(textKey(detail))
    h.combine(kind)
  }
}
public struct ComicReaderPreferencesSnapshot: Hashable, Sendable, ModelCopying {
  public var readerMode: ComicReaderMode
  public var readingDirection: ComicReadingDirection
  public var pageFitMode: ComicPageFitMode
  public var spreadMode: ComicSpreadMode
  public var pageTurnStyle: PageTurnStyle
  public var splitWidePages: Bool
  public var resumeAnchorPage: Int?
  public var resumeSegment: ComicPageSegment?
  public var resumeScrollOffsetRatio: Float?
  public var resumeProgressPage: Int?
  public init(
    readerMode: ComicReaderMode, readingDirection: ComicReadingDirection,
    pageFitMode: ComicPageFitMode, spreadMode: ComicSpreadMode,
    pageTurnStyle: PageTurnStyle = .Slide, splitWidePages: Bool, resumeAnchorPage: Int? = nil,
    resumeSegment: ComicPageSegment?, resumeScrollOffsetRatio: Float? = nil,
    resumeProgressPage: Int? = nil
  ) {
    self.readerMode = readerMode
    self.readingDirection = readingDirection
    self.pageFitMode = pageFitMode
    self.spreadMode = spreadMode
    self.pageTurnStyle = pageTurnStyle
    self.splitWidePages = splitWidePages
    self.resumeAnchorPage = resumeAnchorPage
    self.resumeSegment = resumeSegment
    self.resumeScrollOffsetRatio = resumeScrollOffsetRatio
    self.resumeProgressPage = resumeProgressPage
  }
}

@MainActor @Observable public final class ComicsReaderState {
  private var pageCount: Int
  public private(set) var currentPage: Int
  public private(set) var isCurrentPageZoomed = false
  public private(set) var readerMode: ComicReaderMode
  public private(set) var readingDirection: ComicReadingDirection
  public private(set) var pageFitMode: ComicPageFitMode
  public private(set) var spreadMode: ComicSpreadMode
  public private(set) var pageTurnStyle: PageTurnStyle
  public private(set) var splitWidePages: Bool
  public private(set) var resumeAnchorPage: Int
  public private(set) var resumeSegment: ComicPageSegment?
  public private(set) var resumeScrollOffsetRatio: Float?
  public private(set) var explicitlyFinished = false
  private var hasUserNavigated = false
  private var hasExplicitReaderMode = false
  private var hasExplicitReadingDirection = false
  private var hasExplicitPageFitMode = false
  private var hasExplicitSpreadMode = false
  private var hasExplicitPageTurnStyle = false
  private var hasExplicitSplitWidePages = false
  private var hasRestoredResumeAnchor = false
  private var hasRestoredResumeSegment = false
  private var hasRestoredResumeScrollOffsetRatio = false
  public init(
    initialPage: Int, pageCount: Int, initialReaderMode: ComicReaderMode = .paged,
    initialReadingDirection: ComicReadingDirection = .ltr,
    initialPageFitMode: ComicPageFitMode = .FitPage, initialSpreadMode: ComicSpreadMode = .Auto,
    initialPageTurnStyle: PageTurnStyle = .Slide, initialSplitWidePages: Bool = false,
    initialResumeAnchorPage: Int? = nil, initialResumeSegment: ComicPageSegment? = nil,
    initialResumeScrollOffsetRatio: Float? = nil
  ) {
    self.pageCount = pageCount
    currentPage = initialPage
    readerMode = initialReaderMode
    readingDirection = initialReadingDirection
    pageFitMode = initialPageFitMode
    spreadMode = initialSpreadMode
    pageTurnStyle = initialPageTurnStyle
    splitWidePages = initialSplitWidePages
    resumeAnchorPage = initialResumeAnchorPage ?? initialPage
    resumeSegment = sanitizeComicResumeSegment(segment: initialResumeSegment)
    resumeScrollOffsetRatio = sanitizeComicResumeScrollOffsetRatio(
      ratio: initialResumeScrollOffsetRatio)
    hasRestoredResumeAnchor = initialResumeAnchorPage != nil
    hasRestoredResumeSegment = resumeSegment != nil
    hasRestoredResumeScrollOffsetRatio = resumeScrollOffsetRatio != nil
  }
  public var progressLabel: String { "\(currentPage + 1) / \(pageCount)" }
  private func page(_ value: Int) throws -> Int {
    guard pageCount > 0 else { throw ReaderGeometryError.invalidBounds }
    return clamped(value, 0, pageCount - 1)
  }
  // A pair stores its first page as the anchor even when progress is on the
  // second. Follow that exact page if rotation or a wide scan splits the pair.
  var pagedResumePage: Int {
    currentPage > 0 && resumeAnchorPage == currentPage - 1 ? currentPage : resumeAnchorPage
  }
  public func finishBook() throws {
    let last = completedComicPageIndex(pageCount: pageCount)
    if readerMode == .verticalScroll {
      try onContinuousPositionSettled(pageIndex: last, offsetRatio: ContinuousStripEndOffsetRatio)
    } else {
      try onPageSettled(pageIndex: last, resumeAnchorPage: resumeAnchorPage)
    }
    hasUserNavigated = true
    explicitlyFinished = true
  }
  public func onPageSettled(
    pageIndex: Int, resumeAnchorPage: Int? = nil, segment: ComicPageSegment? = nil
  ) throws {
    let segment = sanitizeComicResumeSegment(segment: segment)
    if pageIndex != currentPage {
      explicitlyFinished = false
      hasUserNavigated = true
    }
    currentPage = pageIndex
    self.resumeAnchorPage = try page(resumeAnchorPage ?? pageIndex)
    resumeSegment = segment
    resumeScrollOffsetRatio = nil
    hasRestoredResumeAnchor = true
    hasRestoredResumeSegment = segment != nil
    hasRestoredResumeScrollOffsetRatio = false
  }
  public func onCurrentPageZoomChanged(isZoomed: Bool) { isCurrentPageZoomed = isZoomed }
  public func onReaderModeChanged(mode: ComicReaderMode) throws {
    hasExplicitReaderMode = true
    readerMode = mode
    resumeAnchorPage = try page(currentPage)
    resumeSegment = nil
    resumeScrollOffsetRatio = nil
    hasRestoredResumeAnchor = true
    hasRestoredResumeSegment = false
    hasRestoredResumeScrollOffsetRatio = false
  }
  @discardableResult public func restoreReaderModeIfUnchanged(mode: ComicReaderMode) -> Bool {
    if hasExplicitReaderMode || readerMode == mode { return false }
    self.readerMode = mode
    return true
  }
  public func onReadingDirectionChanged(direction: ComicReadingDirection) {
    hasExplicitReadingDirection = true
    self.readingDirection = direction
  }
  @discardableResult public func restoreReadingDirectionIfUnchanged(
    direction: ComicReadingDirection
  ) -> Bool {
    if hasExplicitReadingDirection || readingDirection == direction { return false }
    self.readingDirection = direction
    return true
  }
  public func onPageFitModeChanged(fitMode: ComicPageFitMode) {
    hasExplicitPageFitMode = true
    self.pageFitMode = fitMode
  }
  @discardableResult public func restorePageFitModeIfUnchanged(fitMode: ComicPageFitMode) -> Bool {
    if hasExplicitPageFitMode || pageFitMode == fitMode { return false }
    self.pageFitMode = fitMode
    return true
  }
  public func onSpreadModeChanged(spreadMode: ComicSpreadMode) {
    hasExplicitSpreadMode = true
    self.spreadMode = spreadMode
  }
  @discardableResult public func restoreSpreadModeIfUnchanged(spreadMode: ComicSpreadMode) -> Bool {
    if hasExplicitSpreadMode || self.spreadMode == spreadMode { return false }
    self.spreadMode = spreadMode
    return true
  }
  public func onPageTurnStyleChanged(pageTurnStyle: PageTurnStyle) {
    hasExplicitPageTurnStyle = true
    self.pageTurnStyle = pageTurnStyle
  }
  @discardableResult public func restorePageTurnStyleIfUnchanged(pageTurnStyle: PageTurnStyle)
    -> Bool
  {
    if hasExplicitPageTurnStyle || self.pageTurnStyle == pageTurnStyle { return false }
    self.pageTurnStyle = pageTurnStyle
    return true
  }
  public func onSplitWidePagesChanged(enabled: Bool) {
    hasExplicitSplitWidePages = true
    self.splitWidePages = enabled
  }
  @discardableResult public func restoreSplitWidePagesIfUnchanged(enabled: Bool) -> Bool {
    if hasExplicitSplitWidePages || splitWidePages == enabled { return false }
    self.splitWidePages = enabled
    return true
  }
  public func onContinuousPositionSettled(pageIndex: Int, offsetRatio: Float?) throws {
    let safe = try page(pageIndex)
    if safe != currentPage { explicitlyFinished = false }
    if safe != currentPage || resumeScrollOffsetRatio != offsetRatio { hasUserNavigated = true }
    currentPage = safe
    resumeAnchorPage = safe
    resumeSegment = nil
    resumeScrollOffsetRatio = sanitizeComicResumeScrollOffsetRatio(ratio: offsetRatio)
    hasRestoredResumeAnchor = true
    hasRestoredResumeSegment = false
    hasRestoredResumeScrollOffsetRatio = resumeScrollOffsetRatio != nil
  }
  public func onContinuousRestoreLanded(pageIndex: Int, offsetRatio: Float?) throws {
    guard !explicitlyFinished else { return }
    currentPage = try page(pageIndex)
    resumeAnchorPage = currentPage
    resumeSegment = nil
    resumeScrollOffsetRatio = sanitizeComicResumeScrollOffsetRatio(ratio: offsetRatio)
  }
  @discardableResult public func restorePageIfUnchanged(pageIndex: Int) throws -> Bool {
    let safe = try page(pageIndex)
    if hasUserNavigated || currentPage == safe { return false }
    currentPage = safe
    if resumeAnchorPage != safe {
      resumeAnchorPage = safe
      resumeSegment = nil
      resumeScrollOffsetRatio = nil
      hasRestoredResumeSegment = false
      hasRestoredResumeScrollOffsetRatio = false
    }
    return true
  }
  @discardableResult public func restoreResumeAnchorIfUnchanged(pageIndex: Int?) throws -> Bool {
    guard let pageIndex else { return false }
    let safe = try page(pageIndex)
    if hasUserNavigated || hasRestoredResumeAnchor || resumeAnchorPage == safe { return false }
    resumeAnchorPage = safe
    hasRestoredResumeAnchor = true
    return true
  }
  @discardableResult public func restoreResumeSegmentIfUnchanged(segment: ComicPageSegment?) -> Bool
  {
    let sanitized = sanitizeComicResumeSegment(segment: segment)
    if hasUserNavigated || hasRestoredResumeSegment || resumeSegment == sanitized { return false }
    resumeSegment = sanitized
    hasRestoredResumeSegment = sanitized != nil
    return true
  }
  @discardableResult public func restoreResumeScrollOffsetRatioIfUnchanged(ratio: Float?) -> Bool {
    let sanitized = sanitizeComicResumeScrollOffsetRatio(ratio: ratio)
    if hasUserNavigated || hasRestoredResumeScrollOffsetRatio
      || resumeScrollOffsetRatio == sanitized
    {
      return false
    }
    resumeScrollOffsetRatio = sanitized
    hasRestoredResumeScrollOffsetRatio = sanitized != nil
    return true
  }
  public func syncPageCount(pageCount: Int) {
    let safe = max(1, pageCount)
    if self.pageCount == safe { return }
    self.pageCount = safe
    currentPage = clamped(currentPage, 0, safe - 1)
    resumeAnchorPage = clamped(resumeAnchorPage, 0, safe - 1)
  }
  public func save() -> ComicsReaderSavedState {
    .init(values: [
      .int(currentPage), .int(isCurrentPageZoomed ? 1 : 0), .string(readerMode.rawValue),
      .string(readingDirection.rawValue),
      .string(pageFitMode.rawValue), .string(spreadMode.rawValue), .int(splitWidePages ? 1 : 0),
      .int(resumeAnchorPage),
      .string(sanitizeComicResumeSegment(segment: resumeSegment)?.rawValue ?? ""),
      resumeScrollOffsetRatio.map(ComicSavedValue.float) ?? .null,
      .int(hasUserNavigated ? 1 : 0), .int(hasExplicitReaderMode ? 1 : 0),
      .int(hasExplicitReadingDirection ? 1 : 0),
      .int(hasExplicitPageFitMode ? 1 : 0), .int(hasExplicitSpreadMode ? 1 : 0),
      .int(hasExplicitSplitWidePages ? 1 : 0),
      .int(hasRestoredResumeAnchor ? 1 : 0), .int(hasRestoredResumeSegment ? 1 : 0),
      .int(hasRestoredResumeScrollOffsetRatio ? 1 : 0),
      .string(pageTurnStyle.rawValue), .int(hasExplicitPageTurnStyle ? 1 : 0),
      .int(explicitlyFinished ? 1 : 0),
    ])
  }
  public static func restore(_ saved: ComicsReaderSavedState, pageCount: Int) throws
    -> ComicsReaderState
  {
    let v = saved.values
    func value(_ i: Int) -> ComicSavedValue { v.indices.contains(i) ? v[i] : .null }
    guard pageCount > 0, let initial = value(0).int,
      let mode = value(2).string.flatMap(ComicReaderMode.init(rawValue:)),
      let direction = value(3).string.flatMap(ComicReadingDirection.init(rawValue:)),
      let fit = value(4).string.flatMap(ComicPageFitMode.init(rawValue:)),
      let spread = value(5).string.flatMap(ComicSpreadMode.init(rawValue:))
    else { throw ComicReaderError.invalidSavedState }
    let turn: PageTurnStyle
    if let raw = value(19).string {
      guard let parsed = PageTurnStyle(rawValue: raw) else {
        throw ComicReaderError.invalidSavedState
      }
      turn = parsed
    } else {
      turn = .Slide
    }
    let segment: ComicPageSegment?
    if let raw = value(8).string, nonblank(raw) != nil {
      guard let parsed = ComicPageSegment(rawValue: raw) else {
        throw ComicReaderError.invalidSavedState
      }
      segment = parsed
    } else {
      segment = nil
    }
    let state = ComicsReaderState(
      initialPage: clamped(initial, 0, pageCount - 1), pageCount: pageCount,
      initialReaderMode: mode,
      initialReadingDirection: direction, initialPageFitMode: fit, initialSpreadMode: spread,
      initialPageTurnStyle: turn,
      initialSplitWidePages: value(6).int == 1, initialResumeAnchorPage: value(7).int,
      initialResumeSegment: segment, initialResumeScrollOffsetRatio: value(9).float)
    state.isCurrentPageZoomed = value(1).int == 1
    state.hasUserNavigated = value(10).int == 1
    state.hasExplicitReaderMode = value(11).int == 1
    state.hasExplicitReadingDirection = value(12).int == 1
    state.hasExplicitPageFitMode = value(13).int == 1
    state.hasExplicitSpreadMode = value(14).int == 1
    state.hasExplicitSplitWidePages = value(15).int == 1
    state.hasRestoredResumeAnchor = value(16).int == 1
    state.hasRestoredResumeSegment = value(17).int == 1
    state.hasRestoredResumeScrollOffsetRatio = value(18).int == 1
    state.hasExplicitPageTurnStyle = value(20).int == 1
    state.explicitlyFinished = value(21).int == 1
    return state
  }
}
public enum ComicSavedValue: Hashable, Codable, Sendable {
  case int(Int)
  case float(Float)
  case string(String)
  case null
  var int: Int? { if case .int(let x) = self { x } else { nil } }
  var float: Float? { if case .float(let x) = self { x } else { nil } }
  var string: String? { if case .string(let x) = self { x } else { nil } }
}
public struct ComicsReaderSavedState: Hashable, Codable, Sendable {
  public var values: [ComicSavedValue]
  public init(values: [ComicSavedValue]) { self.values = values }
}
public func sanitizeComicResumeSegment(segment: ComicPageSegment?) -> ComicPageSegment? {
  segment == .Full ? segment : nil
}
public func sanitizeComicResumeScrollOffsetRatio(ratio: Float?) -> Float? {
  ratio.flatMap { $0.isFinite ? clamped($0, 0, 1) : nil }
}
public func isComicProgressFinished(
  pageIndex: Int, pageCount: Int, segment: ComicPageSegment?,
  readingDirection: ComicReadingDirection, readerMode: ComicReaderMode = .paged,
  scrollOffsetRatio: Float? = nil
) -> Bool {
  if pageCount <= 0 || pageIndex < pageCount - 1 { return false }
  if pageIndex > pageCount - 1 { return true }
  if readerMode == .verticalScroll {
    return (scrollOffsetRatio ?? 0) >= ContinuousStripEndOffsetRatio
  }
  switch segment ?? .Full {
  case .Full: return true
  case .LeftHalf: return readingDirection == .rtl
  case .RightHalf: return readingDirection == .ltr
  }
}

public protocol ComicPageSource: Sendable {
  func getPages(item: ReadableItem) -> [ComicPageSpec]
  func observePages(item: ReadableItem) -> ModelFlow<[ComicPageSpec]>
  func pagesUnavailableDiagnostic(item: ReadableItem) -> ComicPagesUnavailableDiagnostic
  func observePagesUnavailableDiagnostic(item: ReadableItem) -> ModelFlow<
    ComicPagesUnavailableDiagnostic
  >
  func observePagePreviewVersion(
    item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions
  ) -> ModelFlow<Int64>
  func loadPageMetadata(item: ReadableItem, page: ComicPageSpec) async throws -> ComicPageMetadata?
  func loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority)
    async throws -> ComicPageLoadResult
  func loadPagePreview(item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions)
    async throws -> ComicPagePreviewResult
  func loadPagePreviewMetadata(
    item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions
  ) async throws -> ComicPageMetadata?
  func loadCachedPagePreviewMetadata(
    item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions
  ) async throws -> ComicPageMetadata?
  func prefetchPagePreviews(
    item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions,
    priorityPageIndex: Int?)
  func prefetchAround(item: ReadableItem, settledPageIndex: Int, pageCount: Int)
  func prefetchAround(
    item: ReadableItem, settledPageIndex: Int, pageCount: Int, window: ComicPagePrefetchWindow)
}
private func comicFlowOf<T: Sendable>(_ value: T) -> ModelFlow<T> {
  ModelFlow {
    AsyncThrowingStream {
      $0.yield(value)
      $0.finish()
    }
  }
}
extension ComicPageSource {
  public func observePages(item: ReadableItem) -> ModelFlow<[ComicPageSpec]> {
    comicFlowOf(getPages(item: item))
  }
  public func pagesUnavailableDiagnostic(item: ReadableItem) -> ComicPagesUnavailableDiagnostic {
    .init(
      title: "No comic pages available",
      detail:
        "itemId=\(item.id), source=\(item.sourceType.rawValue), format=\(item.format.rawValue)")
  }
  public func observePagesUnavailableDiagnostic(item: ReadableItem) -> ModelFlow<
    ComicPagesUnavailableDiagnostic
  > { comicFlowOf(pagesUnavailableDiagnostic(item: item)) }
  public func observePagePreviewVersion(
    item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions
  ) -> ModelFlow<Int64> { comicFlowOf(0) }
  public func loadPageMetadata(item: ReadableItem, page: ComicPageSpec) async throws
    -> ComicPageMetadata?
  { nil }
  public func loadPageImage(item: ReadableItem, page: ComicPageSpec) async throws
    -> ComicPageLoadResult
  { try await loadPageImage(item: item, page: page, priority: .Visible) }
  public func loadPagePreview(
    item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions
  ) async throws -> ComicPagePreviewResult { .unavailable }
  public func loadPagePreviewMetadata(
    item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions
  ) async throws -> ComicPageMetadata? { nil }
  public func loadCachedPagePreviewMetadata(
    item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions
  ) async throws -> ComicPageMetadata? { nil }
  public func prefetchPagePreviews(
    item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions,
    priorityPageIndex: Int?
  ) {}
  public func prefetchPagePreviews(
    item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions = .default
  ) { prefetchPagePreviews(item: item, pages: pages, options: options, priorityPageIndex: nil) }
  public func prefetchPagePreviews(
    item: ReadableItem, pages: [ComicPageSpec], priorityPageIndex: Int?
  ) {
    prefetchPagePreviews(
      item: item, pages: pages, options: .default, priorityPageIndex: priorityPageIndex)
  }
  public func prefetchAround(item: ReadableItem, settledPageIndex: Int, pageCount: Int) {}
  public func prefetchAround(
    item: ReadableItem, settledPageIndex: Int, pageCount: Int, window: ComicPagePrefetchWindow
  ) { prefetchAround(item: item, settledPageIndex: settledPageIndex, pageCount: pageCount) }
  public func loadPagePreview(item: ReadableItem, page: ComicPageSpec) async throws
    -> ComicPagePreviewResult
  { try await loadPagePreview(item: item, page: page, options: .default) }
  public func loadPagePreviewMetadata(item: ReadableItem, page: ComicPageSpec) async throws
    -> ComicPageMetadata?
  { try await loadPagePreviewMetadata(item: item, page: page, options: .default) }
  public func loadCachedPagePreviewMetadata(item: ReadableItem, page: ComicPageSpec) async throws
    -> ComicPageMetadata?
  { try await loadCachedPagePreviewMetadata(item: item, page: page, options: .default) }
}
public protocol ComicReaderProgressStore: Sendable {
  var isHydratedFlow: CurrentValueFlow<Bool> { get }
  var savedPagesFlow: CurrentValueFlow<ModelStringMap<Int>> { get }
  func loadPage(item: ReadableItem) -> Int?
  func isFinished(item: ReadableItem) -> Bool
  func savePage(item: ReadableItem, pageIndex: Int, pageCount: Int, isFinished: Bool)
  func flushPendingWrites() async throws
  func requestFlushPendingWrites()
}
extension ComicReaderProgressStore {
  public func isFinished(item: ReadableItem) -> Bool { false }
  public func savePage(item: ReadableItem, pageIndex: Int, pageCount: Int) {
    savePage(
      item: item, pageIndex: pageIndex, pageCount: pageCount,
      isFinished: pageCount > 0 && pageIndex >= pageCount - 1)
  }
  public func flushPendingWrites() async throws {}
  public func requestFlushPendingWrites() {}
}
public protocol ComicReaderPreferencesStore: Sendable {
  var isHydratedFlow: CurrentValueFlow<Bool> { get }
  var savedPreferencesFlow: CurrentValueFlow<ModelStringMap<ComicReaderPreferencesSnapshot>> { get }
  func observePreferences(item: ReadableItem) -> ModelFlow<ComicReaderPreferencesSnapshot?>
  func loadReadingDirection(item: ReadableItem) -> ComicReadingDirection
  func saveReadingDirection(item: ReadableItem, direction: ComicReadingDirection)
  func loadReaderMode(item: ReadableItem) -> ComicReaderMode
  func saveReaderMode(item: ReadableItem, mode: ComicReaderMode)
  func loadPageFitMode(item: ReadableItem) -> ComicPageFitMode
  func savePageFitMode(item: ReadableItem, fitMode: ComicPageFitMode)
  func loadSpreadMode(item: ReadableItem) -> ComicSpreadMode
  func saveSpreadMode(item: ReadableItem, spreadMode: ComicSpreadMode)
  func loadPageTurnStyle(item: ReadableItem) -> PageTurnStyle
  func savePageTurnStyle(item: ReadableItem, pageTurnStyle: PageTurnStyle)
  func loadSplitWidePages(item: ReadableItem) -> Bool
  func saveSplitWidePages(item: ReadableItem, enabled: Bool)
  func loadResumeAnchorPage(item: ReadableItem) -> Int?
  func saveResumeAnchorPage(item: ReadableItem, pageIndex: Int?, progressPage: Int?)
  func loadResumeSegment(item: ReadableItem) -> ComicPageSegment?
  func saveResumeSegment(item: ReadableItem, segment: ComicPageSegment?)
  func loadResumeScrollOffsetRatio(item: ReadableItem) -> Float?
  func saveResumeScrollOffsetRatio(item: ReadableItem, ratio: Float?)
}
extension ComicReaderPreferencesStore {
  public func observePreferences(item: ReadableItem) -> ModelFlow<ComicReaderPreferencesSnapshot?> {
    let flow = savedPreferencesFlow
    return ModelFlow {
      let cursor = ComicPreferenceCursor(flow.makeAsyncIterator(), itemId: item.id)
      return AsyncThrowingStream(unfolding: { try await cursor.next() })
    }
  }
  public func loadReadingDirection(item: ReadableItem) -> ComicReadingDirection { .ltr }
  public func saveReadingDirection(item: ReadableItem, direction: ComicReadingDirection) {}
  public func loadReaderMode(item: ReadableItem) -> ComicReaderMode { .paged }
  public func saveReaderMode(item: ReadableItem, mode: ComicReaderMode) {}
  public func loadPageFitMode(item: ReadableItem) -> ComicPageFitMode { .FitPage }
  public func savePageFitMode(item: ReadableItem, fitMode: ComicPageFitMode) {}
  public func loadSpreadMode(item: ReadableItem) -> ComicSpreadMode { .Auto }
  public func saveSpreadMode(item: ReadableItem, spreadMode: ComicSpreadMode) {}
  public func loadPageTurnStyle(item: ReadableItem) -> PageTurnStyle { .Slide }
  public func savePageTurnStyle(item: ReadableItem, pageTurnStyle: PageTurnStyle) {}
  public func loadSplitWidePages(item: ReadableItem) -> Bool { false }
  public func saveSplitWidePages(item: ReadableItem, enabled: Bool) {}
  public func loadResumeAnchorPage(item: ReadableItem) -> Int? { nil }
  public func saveResumeAnchorPage(item: ReadableItem, pageIndex: Int?, progressPage: Int?) {}
  public func loadResumeSegment(item: ReadableItem) -> ComicPageSegment? { nil }
  public func saveResumeSegment(item: ReadableItem, segment: ComicPageSegment?) {}
  public func loadResumeScrollOffsetRatio(item: ReadableItem) -> Float? { nil }
  public func saveResumeScrollOffsetRatio(item: ReadableItem, ratio: Float?) {}
}
private actor ComicPreferenceCursor {
  private var iterator: ModelFlow<ModelStringMap<ComicReaderPreferencesSnapshot>>.AsyncIterator
  private let itemId: String
  init(
    _ iterator: ModelFlow<ModelStringMap<ComicReaderPreferencesSnapshot>>.AsyncIterator,
    itemId: String
  ) {
    self.iterator = iterator
    self.itemId = itemId
  }
  func next() async throws -> ComicReaderPreferencesSnapshot?? {
    var iterator = self.iterator
    let value = try await iterator.next(isolation: self)
    self.iterator = iterator
    return value.map { $0[itemId] }
  }
}
