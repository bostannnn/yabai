import CoreModel
import Foundation

public struct ReaderOffset: Hashable, Sendable {
  public var x: Float
  public var y: Float
  public init(x: Float, y: Float) {
    self.x = x
    self.y = y
  }
  public init(_ point: CGPoint) { self.init(x: Float(point.x), y: Float(point.y)) }
  public var cgPoint: CGPoint { CGPoint(x: CGFloat(x), y: CGFloat(y)) }
  public static let zero = Self(x: 0, y: 0)
  public var isFinite: Bool { x.isFinite && y.isFinite }
  public func getDistance() -> Float { sqrt(x * x + y * y) }
  public static func + (a: Self, b: Self) -> Self { Self(x: a.x + b.x, y: a.y + b.y) }
  public static func - (a: Self, b: Self) -> Self { Self(x: a.x - b.x, y: a.y - b.y) }
  public static func * (a: Self, b: Float) -> Self { Self(x: a.x * b, y: a.y * b) }
}
public struct ReaderSize: Hashable, Sendable {
  public var width: Float
  public var height: Float
  public init(width: Float, height: Float) {
    self.width = width
    self.height = height
  }
  public init(_ size: CGSize) { self.init(width: Float(size.width), height: Float(size.height)) }
  public var cgSize: CGSize { CGSize(width: CGFloat(width), height: CGFloat(height)) }
  public static let zero = Self(width: 0, height: 0)
}
public struct ReaderIntSize: Hashable, Sendable {
  public var width: Int
  public var height: Int
  public init(width: Int, height: Int) {
    self.width = width
    self.height = height
  }
  public static let zero = Self(width: 0, height: 0)
  public var center: ReaderOffset { ReaderOffset(x: Float(width) / 2, y: Float(height) / 2) }
}
public struct ReaderIntRect: Hashable, Sendable {
  public var left: Int
  public var top: Int
  public var right: Int
  public var bottom: Int
  public init(left: Int, top: Int, right: Int, bottom: Int) {
    self.left = left
    self.top = top
    self.right = right
    self.bottom = bottom
  }
  public var width: Int { right &- left }
  public var height: Int { bottom &- top }
  public var isEmpty: Bool { left >= right || top >= bottom }
}
public enum ReaderGeometryError: Error { case invalidBounds, notANumber }
// Bounds supplied by callers (unlike the fixed unit intervals) must be checked as Kotlin does.
func checkedClamp(_ value: Float, _ low: Float, _ high: Float) throws -> Float {
  if low > high { throw ReaderGeometryError.invalidBounds }
  return clamped(value, low, high)
}
