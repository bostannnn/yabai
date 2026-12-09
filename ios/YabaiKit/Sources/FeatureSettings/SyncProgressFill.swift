import CoreModel

public func syncProgressFillAfter(current: Float?, reported: Float?) -> Float? {
  guard let reported else { return current }
  let fill = clamped(reported, 0, 1)
  guard let current else { return fill }
  // Kotlin maxOf(Float, Float) propagates NaN and prefers positive zero.
  if current.isNaN || fill.isNaN { return .nan }
  if current == 0 && fill == 0 { return current.sign == .plus ? current : fill }
  return max(current, fill)
}
