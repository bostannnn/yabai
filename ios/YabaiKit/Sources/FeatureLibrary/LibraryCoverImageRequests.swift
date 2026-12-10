import CoreModel
import Foundation

public enum LibraryCoverImageVariant: CaseIterable, Hashable, Sendable {
  case Grid, GridLarge, GridExtraLarge, Detailed, ShelfPreview, ShelfRow
}

public struct IntSize: Hashable, Sendable {
  public var width: Int
  public var height: Int
  public init(width: Int, height: Int) {
    self.width = width
    self.height = height
  }
}
public enum LibraryBitmapConfig: Hashable, Sendable { case argb8888 }
public struct LibraryCoverImageDecodePolicy: Hashable, Sendable {
  public var allowHardware: Bool
  public var bitmapConfig: LibraryBitmapConfig?
}
internal func libraryCoverImageDecodePolicy(_ variant: LibraryCoverImageVariant)
  -> LibraryCoverImageDecodePolicy
{
  LibraryCoverImageDecodePolicy(allowHardware: true, bitmapConfig: nil)
}
internal func libraryCoverImageRequestSize(_ variant: LibraryCoverImageVariant, density: Float = 1)
  -> IntSize
{
  let minimum: (Int, Int)
  let logical: (Int, Int)
  switch variant {
  case .Grid:
    minimum = (480, 720)
    logical = (160, 240)
  case .GridLarge:
    minimum = (720, 1080)
    logical = (180, 270)
  case .GridExtraLarge:
    minimum = (960, 1440)
    logical = (240, 360)
  case .Detailed:
    minimum = (960, 1440)
    logical = (320, 480)
  case .ShelfPreview, .ShelfRow:
    minimum = (320, 480)
    logical = (120, 180)
  }
  let safe = density > 0 ? density : 1
  return IntSize(
    width: max(minimum.0, kotlinInt(Double(ceil(Float(logical.0) * safe)))),
    height: max(minimum.1, kotlinInt(Double(ceil(Float(logical.1) * safe)))))
}
