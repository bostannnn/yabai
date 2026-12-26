import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Observation

@MainActor @Observable public final class ComicPageViewportState {
  private let viewport: ReaderZoomViewportState
  public init(
    initialScale: Float, initialOffsetX: Float, initialOffsetY: Float,
    initialNormalizedOffset: ReaderOffset? = nil,
    frameClock: any ReaderFrameClock = ReaderSystemFrameClock()
  ) throws {
    viewport = try ReaderZoomViewportState(
      initialScale: initialScale, initialOffset: .init(x: initialOffsetX, y: initialOffsetY),
      initialNormalizedOffset: initialNormalizedOffset, minimumScale: 1, maximumScale: 4,
      doubleTapScale: 2, frameClock: frameClock)
  }
  public var scale: Float { viewport.scale }
  public var offset: ReaderOffset { viewport.offset }
  public var isZoomed: Bool { viewport.isZoomed }
  var window: ReaderZoomWindow { viewport.window }
  private(set) var fittedSize = ReaderSize.zero

  func animateReset(coroutineScope: TaskScope) {
    viewport.animateReset(coroutineScope: coroutineScope)
  }

  private func updateLayout(
    containerSize: ReaderIntSize, imageSize: ReaderIntSize, fitMode: ComicPageFitMode
  ) {
    if containerSize.width <= 0 || containerSize.height <= 0 || imageSize.width <= 0
      || imageSize.height <= 0
    {
      fittedSize = .zero
      viewport.updateLayout(newLayout: .Empty)
      return
    }
    let w = Float(containerSize.width) / Float(imageSize.width)
    let h = Float(containerSize.height) / Float(imageSize.height)
    let scale = fitMode == .FitPage ? min(w, h) : fitMode == .FitWidth ? w : h
    let content = ReaderSize(width: Float(imageSize.width) * scale, height: Float(imageSize.height) * scale)
    if fittedSize != content { fittedSize = content }
    viewport.updateLayout(newLayout: .init(viewportSize: containerSize, contentSize: content))
  }
  public func onGesture(
    centroid: ReaderOffset, zoomChange: Float, panChange: ReaderOffset,
    containerSize: ReaderIntSize, imageSize: ReaderIntSize, fitMode: ComicPageFitMode
  ) {
    updateLayout(containerSize: containerSize, imageSize: imageSize, fitMode: fitMode)
    viewport.onGesture(centroid: centroid, zoomChange: zoomChange, panChange: panChange)
  }
  @discardableResult public func onPan(
    panChange: ReaderOffset, containerSize: ReaderIntSize, imageSize: ReaderIntSize,
    fitMode: ComicPageFitMode
  ) -> ReaderOffset {
    updateLayout(containerSize: containerSize, imageSize: imageSize, fitMode: fitMode)
    return viewport.onPan(panChange: panChange)
  }
  @discardableResult public func canPan(
    panIntent: ReaderOffset, containerSize: ReaderIntSize, imageSize: ReaderIntSize,
    fitMode: ComicPageFitMode
  ) -> Bool {
    updateLayout(containerSize: containerSize, imageSize: imageSize, fitMode: fitMode)
    return viewport.canPan(panIntent: panIntent)
  }
  @discardableResult public func canConsumePan(
    panChange: ReaderOffset, containerSize: ReaderIntSize, imageSize: ReaderIntSize,
    fitMode: ComicPageFitMode
  ) -> Bool {
    updateLayout(containerSize: containerSize, imageSize: imageSize, fitMode: fitMode)
    return viewport.canConsumePan(panChange: panChange)
  }
  public func zoomTo(
    targetScale: Float, focalPoint: ReaderOffset, resetOffsetAtMinimum: Bool,
    containerSize: ReaderIntSize, imageSize: ReaderIntSize, fitMode: ComicPageFitMode
  ) {
    updateLayout(containerSize: containerSize, imageSize: imageSize, fitMode: fitMode)
    viewport.zoomTo(
      targetScale: targetScale, focalPoint: focalPoint, resetOffsetAtMinimum: resetOffsetAtMinimum)
  }
  public func animateZoomToggle(
    coroutineScope: TaskScope, focalPoint: ReaderOffset, containerSize: ReaderIntSize,
    imageSize: ReaderIntSize, fitMode: ComicPageFitMode
  ) {
    updateLayout(containerSize: containerSize, imageSize: imageSize, fitMode: fitMode)
    viewport.animateZoomToggle(coroutineScope: coroutineScope, focalPoint: focalPoint)
  }
  public func animateZoomBy(
    coroutineScope: TaskScope, zoomFactor: Float, focalPoint: ReaderOffset,
    containerSize: ReaderIntSize, imageSize: ReaderIntSize, fitMode: ComicPageFitMode
  ) {
    updateLayout(containerSize: containerSize, imageSize: imageSize, fitMode: fitMode)
    viewport.animateZoomBy(
      coroutineScope: coroutineScope, zoomFactor: zoomFactor, focalPoint: focalPoint)
  }
  public func animateReset(
    coroutineScope: TaskScope, containerSize: ReaderIntSize, imageSize: ReaderIntSize,
    fitMode: ComicPageFitMode
  ) {
    updateLayout(containerSize: containerSize, imageSize: imageSize, fitMode: fitMode)
    viewport.animateReset(coroutineScope: coroutineScope)
  }
  @discardableResult public func launchFling(
    coroutineScope: TaskScope, initialVelocity: ReaderOffset, containerSize: ReaderIntSize,
    imageSize: ReaderIntSize, fitMode: ComicPageFitMode
  ) -> ReaderOffset {
    updateLayout(containerSize: containerSize, imageSize: imageSize, fitMode: fitMode)
    return viewport.launchFling(coroutineScope: coroutineScope, initialVelocity: initialVelocity)
  }
  public func stopAnimation() { viewport.stopAnimation() }
  public func reset() { viewport.reset() }
  public func reconcileLayout(
    containerSize: ReaderIntSize, imageSize: ReaderIntSize, fitMode: ComicPageFitMode
  ) { updateLayout(containerSize: containerSize, imageSize: imageSize, fitMode: fitMode) }
  public func save() -> ComicPageViewportSavedState {
    .init(values: [2, scale, viewport.normalizedOffset.x, viewport.normalizedOffset.y])
  }
  public static func restore(
    _ saved: ComicPageViewportSavedState,
    frameClock: any ReaderFrameClock = ReaderSystemFrameClock()
  ) throws -> ComicPageViewportState {
    let v = saved.values
    if v.count >= 4 && v[0] == 2 {
      return try .init(
        initialScale: v[1], initialOffsetX: 0, initialOffsetY: 0,
        initialNormalizedOffset: .init(x: v[2], y: v[3]), frameClock: frameClock)
    }
    guard v.count >= 3 else { throw ComicReaderError.invalidSavedState }
    return try .init(
      initialScale: v[0], initialOffsetX: v[1], initialOffsetY: v[2], frameClock: frameClock)
  }
}
public struct ComicPageViewportSavedState: Hashable, Codable, Sendable {
  public var values: [Float]
  public init(values: [Float]) { self.values = values }
}
