import CoreCommon
import FeatureReaderCore

/// The non-drawing callbacks of comicGestureModifier. The line-50 surface supplies tap events and
/// complete pointer snapshots, and applies the viewport transform and accessibility actions.
@MainActor public final class ComicReaderGestureController {
  public let zoomGestures: ReaderZoomGestureMachine
  private let viewportState: ComicPageViewportState
  private let containerSize: ReaderIntSize
  private let imageSize: ReaderIntSize
  private let readingDirection: ComicReadingDirection
  private let pageFitMode: ComicPageFitMode
  private let animationScope: TaskScope
  private let onInteraction: () -> Void
  private let onToggleOverlay: () -> Void
  private let onNavigatePrevious: () -> Void
  private let onNavigateNext: () -> Void

  public init(
    containerSize: ReaderIntSize, imageSize: ReaderIntSize,
    viewportState: ComicPageViewportState, readingDirection: ComicReadingDirection,
    pageFitMode: ComicPageFitMode, animationScope: TaskScope,
    onInteraction: @escaping () -> Void, onToggleOverlay: @escaping () -> Void,
    onNavigatePrevious: @escaping () -> Void, onNavigateNext: @escaping () -> Void
  ) {
    self.containerSize = containerSize
    self.imageSize = imageSize
    self.viewportState = viewportState
    self.readingDirection = readingDirection
    self.pageFitMode = pageFitMode
    self.animationScope = animationScope
    self.onInteraction = onInteraction
    self.onToggleOverlay = onToggleOverlay
    self.onNavigatePrevious = onNavigatePrevious
    self.onNavigateNext = onNavigateNext
    zoomGestures = ReaderZoomGestureMachine(
      viewportCenter: { containerSize.center },
      canPan: {
        viewportState.canPan(
          panIntent: $0, containerSize: containerSize, imageSize: imageSize, fitMode: pageFitMode)
      },
      onPointerDown: { viewportState.stopAnimation() }, onTransformStart: onInteraction,
      onPan: {
        viewportState.onPan(
          panChange: $0, containerSize: containerSize, imageSize: imageSize, fitMode: pageFitMode)
      },
      onTransform: { centroid, pan, zoom in
        viewportState.onGesture(
          centroid: centroid, zoomChange: zoom, panChange: pan, containerSize: containerSize,
          imageSize: imageSize, fitMode: pageFitMode)
      },
      onTransformEnd: { velocity, _ in
        viewportState.launchFling(
          coroutineScope: animationScope, initialVelocity: velocity, containerSize: containerSize,
          imageSize: imageSize, fitMode: pageFitMode)
      })
  }
  public func onTap(_ point: ReaderOffset) {
    if containerSize.width == 0 { return }
    switch resolveReaderTapAction(
      tapX: point.x, containerWidth: Float(containerSize.width),
      maxZoneWidth: ReaderTapZoneMaxWidth, readingDirection: readingDirection,
      isZoomed: viewportState.isZoomed)
    {
    case .Previous:
      onInteraction()
      onNavigatePrevious()
    case .Next:
      onInteraction()
      onNavigateNext()
    case .ToggleOverlay: onToggleOverlay()
    }
  }
  public func onDoubleTap(_ point: ReaderOffset) {
    onInteraction()
    viewportState.animateZoomToggle(
      coroutineScope: animationScope, focalPoint: point, containerSize: containerSize,
      imageSize: imageSize, fitMode: pageFitMode)
  }
  public func zoomDescription() throws -> String {
    "\(try comicRoundToInt(viewportState.scale*100))% zoom"
  }
  public func zoomIn() { zoomBy(1.5) }
  public func zoomOut() { zoomBy(1 / 1.5) }
  private func zoomBy(_ factor: Float) {
    viewportState.animateZoomBy(
      coroutineScope: animationScope, zoomFactor: factor, focalPoint: containerSize.center,
      containerSize: containerSize, imageSize: imageSize, fitMode: pageFitMode)
  }
  public func resetZoom() {
    viewportState.animateReset(
      coroutineScope: animationScope, containerSize: containerSize, imageSize: imageSize,
      fitMode: pageFitMode)
  }
}
