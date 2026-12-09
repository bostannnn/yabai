import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public struct ComicRasterRect: Hashable, Sendable, ModelCopying {
  public var left: Int
  public var top: Int
  public var width: Int
  public var height: Int
  public init(left: Int, top: Int, width: Int, height: Int) {
    self.left = left
    self.top = top
    self.width = width
    self.height = height
  }
  public var right: Int { left &+ width }
  public var bottom: Int { top &+ height }
  public var hasArea: Bool { width > 0 && height > 0 }
  public var cgRect: CGRect { CGRect(x: left, y: top, width: width, height: height) }
  public func intersect(other: ComicRasterRect) -> ComicRasterRect? {
    let l = max(left, other.left)
    let t = max(top, other.top)
    let r = min(right, other.right)
    let b = min(bottom, other.bottom)
    return r > l && b > t ? .init(left: l, top: t, width: r - l, height: b - t) : nil
  }
}
public struct ComicSpreadRasterLayout: Hashable, Sendable, ModelCopying {
  public var canvasSize: ReaderIntSize
  public var pages: [ComicSpreadRasterPagePlacement]
  public init(canvasSize: ReaderIntSize, pages: [ComicSpreadRasterPagePlacement]) {
    self.canvasSize = canvasSize
    self.pages = pages
  }
}
public struct ComicSpreadRasterPagePlacement: Hashable, Sendable, ModelCopying {
  public var page: ComicSpreadPage
  public var pageBounds: ComicRasterRect
  public var clipBounds: ComicRasterRect
  public var sourceWindow: ComicPageSourceWindow
  public var destinationBounds: ComicRasterRect
  public init(
    page: ComicSpreadPage, pageBounds: ComicRasterRect, clipBounds: ComicRasterRect,
    sourceWindow: ComicPageSourceWindow, destinationBounds: ComicRasterRect
  ) {
    self.page = page
    self.pageBounds = pageBounds
    self.clipBounds = clipBounds
    self.sourceWindow = sourceWindow
    self.destinationBounds = destinationBounds
  }
}
public enum ComicSpreadRasterizer {
  public static func layout(
    spread: ComicPageSpread, imageSizesByPageId: ModelStringMap<ReaderIntSize>,
    canvasSize: ReaderIntSize, pageFitMode: ComicPageFitMode, stitchedSpreadOverlapPx: Int = 0
  ) throws -> ComicSpreadRasterLayout {
    if canvasSize.width <= 0 || canvasSize.height <= 0 || spread.pages.isEmpty {
      return .init(canvasSize: canvasSize, pages: [])
    }
    let double = spread.pages.count == 2
    let fit = double && pageFitMode == .FitPage && spread.pages.allSatisfy { $0.segment == .Full }
    let overlap = double ? max(0, stitchedSpreadOverlapPx) : 0
    let canvas = ComicRasterRect(
      left: 0, top: 0, width: canvasSize.width, height: canvasSize.height)
    let row =
      try fit
      ? fitSpreadBounds(
        spread: spread, imageSizesByPageId: imageSizesByPageId, canvasBounds: canvas) : canvas
    let bounds =
      try double
      ? weightedPageBounds(
        container: row,
        weights: spread.pages.map {
          $0.layoutWeightForSourceSize(sourceSize: imageSizesByPageId[$0.spec.id])
        }, overlapPx: overlap) : [row]
    var placements: [ComicSpreadRasterPagePlacement] = []
    for (i, page) in spread.pages.enumerated() {
      guard bounds.indices.contains(i), bounds[i].hasArea else { continue }
      let b = bounds[i]
      let source = page.compositeSourceSize(imageSizesByPageId)
      let window = page.segment.sourceWindow(imageWidth: source.width, imageHeight: source.height)
      guard let clip = b.intersect(other: fit ? row : canvas)?.intersect(other: canvas) else {
        continue
      }
      placements.append(
        .init(
          page: page, pageBounds: b, clipBounds: clip, sourceWindow: window,
          destinationBounds: try fittedDestinationBounds(
            pageBounds: b, sourceWindow: window, fitMode: fit ? .FitPage : pageFitMode)))
    }
    return .init(canvasSize: canvasSize, pages: placements)
  }
  public static func rasterize(
    spread: ComicPageSpread, pageImagesById: ModelStringMap<ComicImage>, canvasSize: ReaderIntSize,
    pageFitMode: ComicPageFitMode, backgroundColor: ReaderColor, stitchedSpreadOverlapPx: Int = 0
  ) throws -> CGImage {
    guard canvasSize.width > 0 && canvasSize.height > 0 else {
      throw ComicReaderError.invalidArgument("canvasSize must be positive")
    }
    let layout = try layout(
      spread: spread,
      imageSizesByPageId: ModelStringMap(
        pageImagesById.map {
          ($0.key, ReaderIntSize(width: $0.value.image.width, height: $0.value.image.height))
        }), canvasSize: canvasSize, pageFitMode: pageFitMode,
      stitchedSpreadOverlapPx: stitchedSpreadOverlapPx)
    guard let context = comicBitmapContext(width: canvasSize.width, height: canvasSize.height)
    else { throw ComicReaderError.imageAllocation }
    context.translateBy(x: 0, y: CGFloat(canvasSize.height))
    context.scaleBy(x: 1, y: -1)
    context.interpolationQuality = .high
    context.setShouldAntialias(true)
    guard let space = context.colorSpace,
      let color = CGColor(
        colorSpace: space,
        components: [
          CGFloat(backgroundColor.red), CGFloat(backgroundColor.green),
          CGFloat(backgroundColor.blue), CGFloat(backgroundColor.alpha),
        ])
    else { throw ComicReaderError.imageAllocation }
    context.setFillColor(color)
    context.fill(CGRect(x: 0, y: 0, width: canvasSize.width, height: canvasSize.height))
    for p in layout.pages {
      context.saveGState()
      context.clip(to: p.clipBounds.cgRect)
      context.setFillColor(color)
      context.fill(p.pageBounds.cgRect)
      if let image = pageImagesById[p.page.spec.id]?.image, p.destinationBounds.hasArea {
        let l = clamped(p.sourceWindow.offsetX, 0, max(1, image.width) - 1)
        let r = clamped(l + p.sourceWindow.width, l + 1, max(image.width, l + 1))
        let b = clamped(p.sourceWindow.height, 1, max(1, image.height))
        if let crop = image.cropping(to: CGRect(x: l, y: 0, width: r - l, height: b)) {
          // CGContext's image space is bottom-left; compensate within the top-left page destination.
          let rect = p.destinationBounds.cgRect
          context.translateBy(x: rect.minX, y: rect.maxY)
          context.scaleBy(x: 1, y: -1)
          context.draw(crop, in: CGRect(origin: .zero, size: rect.size))
        }
      }
      context.restoreGState()
    }
    guard let result = context.makeImage() else { throw ComicReaderError.imageAllocation }
    return result
  }
}
// CGImage has identity equality. This wrapper lets literal, insertion-ordered model maps retain it.
public struct ComicImage: Hashable, Sendable {
  public let image: CGImage
  public init(_ image: CGImage) { self.image = image }
  public static func == (a: Self, b: Self) -> Bool { a.image === b.image }
  public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(image)) }
}
func comicBitmapContext(width: Int, height: Int) -> CGContext? {
  guard width > 0, height > 0, width <= Int.max / 4,
    let space = CGColorSpace(name: CGColorSpace.sRGB)
  else { return nil }
  return CGContext(
    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
    space: space,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
}
public func comicSpreadCompositeImageSize(
  spread: ComicPageSpread, imageSizesByPageId: ModelStringMap<ReaderIntSize> = [:]
) throws -> ReaderIntSize {
  let sizes = try spread.pages.map { p in
    let source = p.compositeSourceSize(imageSizesByPageId)
    return ReaderIntSize(
      width: max(1, try comicRoundToInt(Float(source.width) * p.segment.widthFraction)),
      height: source.height)
  }
  return try equalHeightCompositeImageSize(
    imageSizes: sizes, minimumAspectRatio: spread.pages.count > 1 ? 0.5 : nil)
}
public func equalHeightCompositeImageSize(
  imageSizes: [ReaderIntSize], minimumAspectRatio: Float? = nil
) throws -> ReaderIntSize {
  let sizes = try imageSizes.filter { $0.width > 0 && $0.height > 0 }.map { size in
    ReaderIntSize(
      width: try minimumAspectRatio.map {
        max(size.width, try comicRoundToInt(Float(size.height) * $0))
      } ?? size.width, height: size.height)
  }
  guard let height = sizes.map(\.height).max() else { return .zero }
  let width = try sizes.reduce(0) {
    $0 + max(1, try comicRoundToInt(Double($1.width) * Double(height) / Double($1.height)))
  }
  return .init(width: width, height: height)
}
extension ComicSpreadPage {
  public func layoutWeightForSourceSize(sourceSize: ReaderIntSize?) -> Float {
    let ratio: Float
    if let s = sourceSize, s.width > 0, s.height > 0 {
      ratio = Float(s.width) / Float(s.height)
    } else {
      ratio = metadata?.aspectRatio ?? 1
    }
    return max(ratio * segment.widthFraction, 0.5)
  }
  fileprivate func compositeSourceSize(_ sizes: ModelStringMap<ReaderIntSize>) -> ReaderIntSize {
    let s = sizes[spec.id]
    return .init(
      width: max(1, s?.width ?? metadata.flatMap { $0.width > 0 ? $0.width : nil } ?? 1000),
      height: max(1, s?.height ?? metadata.flatMap { $0.height > 0 ? $0.height : nil } ?? 1000))
  }
}
private func fitSpreadBounds(
  spread: ComicPageSpread, imageSizesByPageId: ModelStringMap<ReaderIntSize>,
  canvasBounds: ComicRasterRect
) throws -> ComicRasterRect {
  let composite = try comicSpreadCompositeImageSize(
    spread: spread, imageSizesByPageId: imageSizesByPageId)
  let ratio =
    composite.width > 0 && composite.height > 0
    ? Float(composite.width) / Float(composite.height)
    : max(
      1,
      Float(
        spread.pages.reduce(0.0) {
          $0 + Double($1.layoutWeightForSourceSize(sourceSize: imageSizesByPageId[$1.spec.id]))
        }))
  let wide = ratio >= Float(canvasBounds.width) / Float(canvasBounds.height)
  let width =
    try wide ? canvasBounds.width : max(1, comicRoundToInt(Float(canvasBounds.height) * ratio))
  let height =
    try wide ? max(1, comicRoundToInt(Float(canvasBounds.width) / ratio)) : canvasBounds.height
  return .init(
    left: canvasBounds.left + (try comicRoundToInt(Float(canvasBounds.width - width) / 2)),
    top: canvasBounds.top + (try comicRoundToInt(Float(canvasBounds.height - height) / 2)),
    width: width, height: height)
}
private func weightedPageBounds(container: ComicRasterRect, weights: [Float], overlapPx: Int) throws
  -> [ComicRasterRect]
{
  let sum = weights.reduce(0, +)
  let total = sum > 0 ? sum : Float(weights.count)
  var consumed: Float = 0
  return try weights.enumerated().map { i, w in
    let start = try comicRoundToInt(Float(container.width) * consumed / total)
    consumed += w > 0 ? w : 1
    let end =
      try i == weights.count - 1
      ? container.width : comicRoundToInt(Float(container.width) * consumed / total)
    return .init(
      left: container.left + start - (i > 0 ? overlapPx : 0), top: container.top,
      width: max(0, end - start), height: container.height)
  }
}
private func fittedDestinationBounds(
  pageBounds: ComicRasterRect, sourceWindow: ComicPageSourceWindow, fitMode: ComicPageFitMode
) throws -> ComicRasterRect {
  let ws = Float(pageBounds.width) / Float(sourceWindow.width)
  let hs = Float(pageBounds.height) / Float(sourceWindow.height)
  let scale = fitMode == .FitPage ? min(ws, hs) : fitMode == .FitWidth ? ws : hs
  let w = max(1, try comicRoundToInt(Float(sourceWindow.width) * scale))
  let h = max(1, try comicRoundToInt(Float(sourceWindow.height) * scale))
  return .init(
    left: pageBounds.left + (try comicRoundToInt(Float(pageBounds.width - w) / 2)),
    top: pageBounds.top + (try comicRoundToInt(Float(pageBounds.height - h) / 2)), width: w,
    height: h)
}
