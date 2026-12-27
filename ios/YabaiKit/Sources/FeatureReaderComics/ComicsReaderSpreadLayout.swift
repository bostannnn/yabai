import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public let SpreadModeAutoMinWidthDp = 700
public enum ComicContentScale: Sendable { case Fit, FillWidth, FillHeight }
extension ComicPageFitMode {
  public func contentScale() -> ComicContentScale {
    switch self {
    case .FitPage: .Fit
    case .FitWidth: .FillWidth
    case .FitHeight: .FillHeight
    }
  }
}
public enum ComicPageSegment: String, Hashable, Sendable {
  case Full, LeftHalf, RightHalf
  public var idSuffix: String {
    switch self {
    case .Full: "full"
    case .LeftHalf: "left"
    case .RightHalf: "right"
    }
  }
  public var widthFraction: Float { self == .Full ? 1 : 0.5 }
  public func sourceWindow(imageWidth: Int, imageHeight: Int) -> ComicPageSourceWindow {
    let half = max(1, imageWidth / 2)
    return .init(
      offsetX: self == .RightHalf ? max(0, imageWidth - half) : 0,
      width: self == .Full
        ? max(1, imageWidth) : self == .LeftHalf ? max(1, imageWidth - half) : half,
      height: max(1, imageHeight))
  }
}
public struct ComicPageSourceWindow: Hashable, Sendable, ModelCopying {
  public var offsetX: Int
  public var width: Int
  public var height: Int
  public init(offsetX: Int, width: Int, height: Int) {
    self.offsetX = offsetX
    self.width = width
    self.height = height
  }
}
public struct ComicSpreadPage: Hashable, Sendable, ModelCopying {
  public var spec: ComicPageSpec
  public var segment: ComicPageSegment
  public var metadata: ComicPageMetadata?
  public init(
    spec: ComicPageSpec, segment: ComicPageSegment = .Full, metadata: ComicPageMetadata? = nil
  ) {
    self.spec = spec
    self.segment = segment
    self.metadata = metadata
  }
  public var pageIndex: Int { spec.pageIndex }
  public var contentDescription: String {
    spec.contentDescription
      + (segment == .Full ? "" : segment == .LeftHalf ? " (left half)" : " (right half)")
  }
}
public struct ComicPageSpread: Hashable, Sendable, ModelCopying {
  public var id: String
  public var pages: [ComicSpreadPage]
  public var pageIndexes: [Int]
  public var resumePageIndex: Int
  public var progressLabel: String
  public init(
    id: String, pages: [ComicSpreadPage], pageIndexes: [Int], resumePageIndex: Int,
    progressLabel: String
  ) {
    self.id = id
    self.pages = pages
    self.pageIndexes = pageIndexes
    self.resumePageIndex = resumePageIndex
    self.progressLabel = progressLabel
  }
  public static func == (a: Self, b: Self) -> Bool {
    textEquals(a.id, b.id) && a.pages == b.pages && a.pageIndexes == b.pageIndexes
      && a.resumePageIndex == b.resumePageIndex && textEquals(a.progressLabel, b.progressLabel)
  }
  public func hash(into h: inout Hasher) {
    h.combine(textKey(id))
    h.combine(pages)
    h.combine(pageIndexes)
    h.combine(resumePageIndex)
    h.combine(textKey(progressLabel))
  }
  public var resumeSegment: ComicPageSegment? {
    guard pages.count == 1, let page = pages.first, page.pageIndex == resumePageIndex,
      page.segment != .Full
    else { return nil }
    return page.segment
  }
  public func matchesPosition(pageIndex: Int, segment: ComicPageSegment?) -> Bool {
    pageIndexes.contains(pageIndex) && (segment == nil || resumeSegment == segment)
  }
}
// Metadata can change without changing the displayed pages. Conversely, a pair
// and a single wide page can share the same position-based spread ID.
struct ComicSpreadContentKey: Hashable {
  let spreadID: [UInt16]
  let pages: [ComicPageSpec]
  let segments: [ComicPageSegment]
}
extension ComicPageSpread {
  var contentKey: ComicSpreadContentKey {
    .init(spreadID: textKey(id), pages: pages.map(\.spec), segments: pages.map(\.segment))
  }
}
public func shouldUseDoublePageSpreads(
  spreadMode: ComicSpreadMode, maxWidthDp: Float, maxHeightDp: Float, pageCount: Int
) -> Bool {
  if pageCount < 2 { return false }
  switch spreadMode {
  case .Auto: return maxWidthDp >= Float(SpreadModeAutoMinWidthDp) || maxWidthDp > maxHeightDp
  case .Single: return false
  case .Double: return true
  }
}
public func buildComicPageSpreads(
  pages: [ComicPageSpec], readingDirection: ComicReadingDirection, useDoublePageSpreads: Bool,
  pageMetadataById: ModelStringMap<ComicPageMetadata>
) -> [ComicPageSpread] {
  guard let first = pages.first else { return [] }
  func solo(_ page: ComicPageSpec, _ id: String) -> ComicPageSpread {
    .init(
      id: id, pages: [.init(spec: page, metadata: pageMetadataById[page.id])],
      pageIndexes: [page.pageIndex], resumePageIndex: page.pageIndex,
      progressLabel: "\(page.pageIndex + 1) / \(pages.count)")
  }
  if !useDoublePageSpreads { return pages.map { solo($0, "spread-\($0.pageIndex)-full") } }
  var result = [solo(first, "spread-cover")]
  var index = 1
  while index < pages.count {
    let left = pages[index]
    if pageMetadataById[left.id]?.isWide() == true || index + 1 >= pages.count
      || pageMetadataById[pages[index + 1].id]?.isWide() == true
    {
      result.append(solo(left, "spread-\(left.pageIndex)"))
      index += 1
    } else {
      let right = pages[index + 1]
      let pair = readingDirection == .ltr ? [left, right] : [right, left]
      result.append(
        .init(
          id: "spread-\(left.pageIndex)",
          pages: pair.map { .init(spec: $0, metadata: pageMetadataById[$0.id]) },
          pageIndexes: pair.map(\.pageIndex), resumePageIndex: left.pageIndex,
          progressLabel: "\(left.pageIndex+1)-\(right.pageIndex+1) / \(pages.count)"))
      index += 2
    }
  }
  return result
}
/// Single-page layouts (including Scroll) already use the page as their index.
/// In a double layout the cover and wide pages break the pairing pattern.
struct ComicSpreadIndex {
  private let byPage: [Int]?

  init(spreads: [ComicPageSpread], double: Bool, pageCount: Int) {
    guard double else { byPage = nil; return }
    var indexes = Array(repeating: Int.zero, count: pageCount)
    for (index, spread) in spreads.enumerated() {
      for page in spread.pageIndexes where indexes.indices.contains(page) { indexes[page] = index }
    }
    byPage = indexes
  }

  subscript(page: Int) -> Int {
    guard let byPage else { return page }
    return byPage.indices.contains(page) ? byPage[page] : .zero
  }
}

extension Array where Element == ComicPageSpread {
  public func indexOfPage(pageIndex: Int, segment: ComicPageSegment? = nil) -> Int {
    if let segment,
      let index = firstIndex(where: { $0.matchesPosition(pageIndex: pageIndex, segment: segment) })
    {
      return index
    }
    return firstIndex(where: { $0.pageIndexes.contains(pageIndex) }) ?? 0
  }
}
public func comicGestureSurfaceTag(spreadId: String) -> String {
  "comic-gesture-surface-\(spreadId)"
}
