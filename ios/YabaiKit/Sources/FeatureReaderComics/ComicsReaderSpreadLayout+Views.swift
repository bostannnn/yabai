import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import Observation
import SwiftUI
import YabaiUI

@MainActor @Observable final class ComicSpreadSurfaceState {
  private(set) var results: ModelStringMap<ComicPageLoadResult> = [:]
  private(set) var stitchedOverlap = 0
  private(set) var imageSize: ReaderIntSize = .zero
  // A neighbour can start loading during a drag and become active before it finishes.
  // Read activity and results together in the current body, outside the loading task.
  func visibleSize(spread: ComicPageSpread, active: Bool) -> ReaderIntSize? {
    guard active, spread.pages.allSatisfy({ results[$0.spec.id] != nil }) else { return nil }
    return imageSize
  }
  func load(item: ReadableItem, spread: ComicPageSpread, source: any ComicPageSource) async throws {
    let loaded = try await Self.loadPages(item: item, spread: spread, source: source)
    try Task.checkCancellation()
    results = loaded.0; stitchedOverlap = loaded.1
    imageSize = try comicSpreadCompositeImageSize(spread: spread, imageSizesByPageId: results.successImageSizesByPageId)
  }
  @concurrent private static func loadPages(item: ReadableItem, spread: ComicPageSpread,
    source: any ComicPageSource) async throws -> (ModelStringMap<ComicPageLoadResult>, Int) {
    let pages = distinctBy(spread.pages.map(\.spec)) { textKey($0.id) }
    let results = try await withThrowingTaskGroup(of: (Int, ComicPageLoadResult).self) { group in
      for (index, page) in pages.enumerated() {
        group.addTask { (index, try await source.loadVisiblePage(item: item, page: page)) }
      }
      var values: [(Int, ComicPageLoadResult)] = []
      for try await value in group { values.append(value) }
      return ModelStringMap(values.sorted { $0.0 < $1.0 }.map { (pages[$0.0].id, $0.1) })
    }
    try Task.checkCancellation()
    let images = ModelStringMap(results.compactMap { key, value in value.image.map { (key, ComicImage($0)) } })
    return (results, spread.isLikelyStitchedSpread(loadedImagesByPageId: images) ? Int(ComicStitchedSpreadOverlap) : 0)
  }
}
extension ComicPageSource {
  // A failed half of a spread must not discard the successful half or leave a spinner running.
  func loadVisiblePage(item: ReadableItem, page: ComicPageSpec) async throws -> ComicPageLoadResult {
    do { return try await loadPageImage(item: item, page: page, priority: .Visible) }
    catch is CancellationError { throw CancellationError() }
    catch {
      try Task.checkCancellation()
      return .failure("Unable to load this page.")
    }
  }
}
extension ModelStringMap where Value == ComicPageLoadResult {
  var successImageSizesByPageId: ModelStringMap<ReaderIntSize> {
    ModelStringMap<ReaderIntSize>(compactMap { key, result in result.image.map { (key, ReaderIntSize(width: $0.width, height: $0.height)) } })
  }
}

/// Uses the same placements as the curl rasterizer: weighted fit spreads, source windows, and
/// rounded destination rectangles. It draws live pages rather than allocating a canvas bitmap.
public struct ComicSpreadContent: View {
  public let spread: ComicPageSpread
  public let pageFitMode: ComicPageFitMode
  public let results: ModelStringMap<ComicPageLoadResult>
  public let stitchedOverlap: Int
  @Environment(\.appTheme) private var theme
  public init(spread: ComicPageSpread, pageFitMode: ComicPageFitMode,
              results: ModelStringMap<ComicPageLoadResult>, stitchedOverlap: Int = 0) {
    self.spread = spread; self.pageFitMode = pageFitMode; self.results = results; self.stitchedOverlap = stitchedOverlap
  }
  public var body: some View {
    GeometryReader { proxy in
      let size = ReaderIntSize(width: Int(proxy.size.width.rounded()), height: Int(proxy.size.height.rounded()))
      let layout = try? ComicSpreadRasterizer.layout(spread: spread, imageSizesByPageId: results.successImageSizesByPageId,
        canvasSize: size, pageFitMode: pageFitMode, stitchedSpreadOverlapPx: stitchedOverlap)
      ZStack(alignment: .topLeading) {
        theme.comicReaderPageColors.page.color
        ForEach(Array((layout?.pages ?? []).enumerated()), id: \.offset) { _, placement in
          if let image = results[placement.page.spec.id]?.image {
            ComicPageBitmap(image: image, placement: placement)
          } else {
            ReaderPageMessage(message: failureMessage(results[placement.page.spec.id]),
              isLoading: results[placement.page.spec.id] == nil)
              .frame(width: CGFloat(placement.pageBounds.width), height: CGFloat(placement.pageBounds.height))
              .offset(x: CGFloat(placement.pageBounds.left), y: CGFloat(placement.pageBounds.top))
          }
        }
      }.clipped()
    }
  }
  private func failureMessage(_ result: ComicPageLoadResult?) -> String {
    if case .failure(let message) = result { return message }; return "Loading page..."
  }
}
private struct ComicPageBitmap: View {
  let image: CGImage
  let placement: ComicSpreadRasterPagePlacement
  var body: some View {
    Canvas { context, _ in
      let destination = placement.destinationBounds.cgRect
      let source = placement.sourceWindow
      let scale = destination.width / CGFloat(source.width)
      context.clip(to: Path(placement.clipBounds.cgRect))
      // Draw the original texture with its source window aligned to destination, clipping the rest.
      context.clip(to: Path(destination))
      context.draw(Image(decorative: image, scale: 1).interpolation(.high), in: CGRect(
        x: destination.minX - CGFloat(source.offsetX) * scale, y: destination.minY,
        width: CGFloat(image.width) * scale, height: destination.height))
    }.accessibilityLabel(placement.page.contentDescription)
  }
}
struct ReaderPageMessage: View {
  let message: String
  var isLoading = false
  @Environment(\.appTheme) private var theme
  var body: some View {
    let tokens = readerOverlayTokens(theme: theme)
    VStack(spacing: AppLayout.controlInset) {
      if isLoading { AppCircularProgress(color: .primary) }
      Text(message).appTextStyle(DesignTokens.Typography.bodyMedium).foregroundStyle(tokens.colors.secondaryText.color)
    }.frame(maxWidth: .infinity, maxHeight: .infinity).background(tokens.colors.fallbackPage.color)
  }
}

struct ComicSpreadSurface: View {
  let screen: ComicsReaderScreenState
  let spread: ComicPageSpread
  let fit: ComicPageFitMode
  let viewport: ComicPageViewportState?
  let active: Bool
  let onImageSize: (ReaderIntSize) -> Void
  let onZoomChanged: () -> Void
  @State private var state = ComicSpreadSurfaceState()
  var body: some View {
    ComicSpreadContent(spread: spread, pageFitMode: fit, results: state.results,
      stitchedOverlap: state.stitchedOverlap)
      .scaleEffect(CGFloat(viewport?.scale ?? 1))
      .offset(x: CGFloat(viewport?.offset.x ?? 0), y: CGFloat(viewport?.offset.y ?? 0))
      .clipped().accessibilityIdentifier(comicGestureSurfaceTag(spreadId: spread.id))
      .task {
        try? await state.load(item: screen.item, spread: spread, source: screen.source)
      }
      // Read the zoom threshold here with the transform. Only a crossing updates the pager and bars.
      .onChange(of: viewport?.isZoomed) { _, _ in
        if active { onZoomChanged() }
      }
      .onChange(of: state.visibleSize(spread: spread, active: active), initial: true) { _, size in
        guard let size else { return }
        onImageSize(size)
        screen.visiblePagesLoaded(spread.pageIndexes)
      }
  }
}
