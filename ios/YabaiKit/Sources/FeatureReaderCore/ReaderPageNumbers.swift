import CoreModel
import Foundation

public struct ReaderPageNumber: Hashable, Sendable {
  public var label: String
  public var centerFraction: Float
  public init(label: String, centerFraction: Float = 0.5) {
    self.label = label
    self.centerFraction = centerFraction
  }
  public static func == (a: Self, b: Self) -> Bool {
    textEquals(a.label, b.label) && a.centerFraction == b.centerFraction
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(label))
    hasher.combine(centerFraction)
  }
}
/// A plain color value; screen code supplies/converts the color without importing SwiftUI here.
public struct ReaderColor: Hashable, Sendable {
  public var red: Float
  public var green: Float
  public var blue: Float
  public var alpha: Float
  public init(red: Float, green: Float, blue: Float, alpha: Float = 1) {
    self.red = red
    self.green = green
    self.blue = blue
    self.alpha = alpha
  }
}
public enum ReaderPageNumberStyle: Hashable, Sendable {
  case OnPaper(color: ReaderColor)
  case OnImage
}
public func readerPageNumberLeft(centerFraction: Float, containerWidth: Int, labelWidth: Int) throws
  -> Int
{
  let value = clamped(centerFraction, 0, 1) * Float(containerWidth) - Float(labelWidth) / 2
  if value.isNaN { throw ReaderGeometryError.notANumber }
  // Kotlin roundToInt: ties toward positive infinity; saturates at Int32's bounds.
  let rounded = min(max(floor(Double(value) + 0.5), Double(Int32.min)), Double(Int32.max))
  return clamped(Int(rounded), 0, max(containerWidth &- labelWidth, 0))
}
