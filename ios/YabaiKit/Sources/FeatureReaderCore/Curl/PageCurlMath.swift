import CoreModel
import Foundation

public let DefaultPageCurlMaxRadiusFraction: Float = 0.12
public enum PageCurlTarget: String, Hashable, Sendable { case Previous, Next }
public struct PageCurlAxis: Hashable, Sendable {
  public var originX: Float
  public var originY: Float
  public var directionX: Float
  public var directionY: Float
  public var radius: Float
  public init(originX: Float, originY: Float, directionX: Float, directionY: Float, radius: Float) {
    self.originX = originX
    self.originY = originY
    self.directionX = directionX
    self.directionY = directionY
    self.radius = radius
  }
}
public struct PageCurlSheet: Hashable, Sendable {
  public var hingeX: Float
  public var top: Float
  public var bottom: Float
  public var width: Float
  public var outward: Float
  public init(hingeX: Float, top: Float, bottom: Float, width: Float, outward: Float) {
    self.hingeX = hingeX
    self.top = top
    self.bottom = bottom
    self.width = width
    self.outward = outward
  }
  public func grabPoint(y: Float) throws -> ReaderOffset {
    ReaderOffset(x: hingeX + outward * width, y: try checkedClamp(y, top, bottom))
  }
  public func turnedPoint(grab: ReaderOffset) -> ReaderOffset {
    ReaderOffset(x: 2 * hingeX - grab.x, y: grab.y)
  }
  public func turnFraction(grab: ReaderOffset, edge: ReaderOffset) -> Float {
    if width <= 0 { return 0 }
    return clamped((grab.x - edge.x) * outward / (2 * width), 0, 1)
  }
}
public func resolvePageCurlTarget(horizontalDrag: Float, rightToLeft: Bool, touchSlop: Float)
  -> PageCurlTarget?
{
  if abs(horizontalDrag) <= touchSlop { return nil }
  let forward = rightToLeft ? horizontalDrag > 0 : horizontalDrag < 0
  return forward ? .Next : .Previous
}
public func clampPageCurlEdge(sheet: PageCurlSheet, grab: ReaderOffset, edge: ReaderOffset)
  -> ReaderOffset
{
  let top = ReaderOffset(x: sheet.hingeX, y: sheet.top)
  let bottom = ReaderOffset(x: sheet.hingeX, y: sheet.bottom)
  let topReach = (grab - top).getDistance()
  let bottomReach = (grab - bottom).getDistance()
  var clamped = edge
  for _ in 0..<6 {
    clamped = projectIntoDisk(clamped, center: top, radius: topReach)
    clamped = projectIntoDisk(clamped, center: bottom, radius: bottomReach)
  }
  return clamped
}
public func calculatePageCurlAxis(
  sheet: PageCurlSheet, grab: ReaderOffset, edge: ReaderOffset, maxRadius: Float? = nil
) -> PageCurlAxis {
  let maxRadius = maxRadius ?? sheet.width * DefaultPageCurlMaxRadiusFraction
  let dx = grab.x - edge.x
  let dy = grab.y - edge.y
  let distance = sqrt(dx * dx + dy * dy)
  if distance < 0.01 {
    return .init(
      originX: grab.x + sheet.outward * (maxRadius + 1), originY: grab.y,
      directionX: sheet.outward, directionY: 0, radius: maxRadius)
  }
  let directionX = dx / distance
  let directionY = dy / distance
  let grabCoordinate = grab.x * directionX + grab.y * directionY
  let bisector = grabCoordinate - distance / 2
  let spine = max(
    sheet.hingeX * directionX + sheet.top * directionY,
    sheet.hingeX * directionX + sheet.bottom * directionY)
  let margin = max(bisector - spine, 0)
  let radius = min(maxRadius, 2 * margin / Float.pi)
  let line =
    distance >= Float.pi * radius
    ? bisector - Float.pi * radius / 2
    : grabCoordinate - solvePageCurlRollArc(distance: distance, radius: radius)
  let shift = line - bisector
  return .init(
    originX: (grab.x + edge.x) / 2 + directionX * shift,
    originY: (grab.y + edge.y) / 2 + directionY * shift,
    directionX: directionX, directionY: directionY, radius: radius)
}
public func solvePageCurlRollArc(distance: Float, radius: Float) -> Float {
  if radius <= 0 { return 0 }
  var low: Float = 0
  var high = Float.pi * radius
  for _ in 0..<24 {
    let middle = (low + high) / 2
    if middle - radius * sin(middle / radius) < distance { low = middle } else { high = middle }
  }
  return (low + high) / 2
}
private func projectIntoDisk(_ point: ReaderOffset, center: ReaderOffset, radius: Float)
  -> ReaderOffset
{
  let offset = point - center
  let distance = offset.getDistance()
  if distance <= radius || distance <= 0 { return point }
  return center + offset * (radius / distance)
}
