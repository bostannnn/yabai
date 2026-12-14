import CoreModel

public enum ReaderTapSide: String, Hashable, Sendable { case Left, Middle, Right }
public let ReaderTapZoneMaxWidth: Float = 160
public func readerTapZoneWidth(width: Float, maxZoneWidth: Float) -> Float {
  max(min(width * 0.25, maxZoneWidth), 0)
}
public func readerTapSide(tapX: Float, width: Float, maxZoneWidth: Float) -> ReaderTapSide {
  if width <= 0 { return .Middle }
  let zone = readerTapZoneWidth(width: width, maxZoneWidth: maxZoneWidth)
  if tapX <= zone { return .Left }
  if tapX >= width - zone { return .Right }
  return .Middle
}
public func readerTapSide(tapX: Float, width: Float) -> ReaderTapSide {
  readerTapSide(tapX: tapX, width: width, maxZoneWidth: ReaderTapZoneMaxWidth)
}
