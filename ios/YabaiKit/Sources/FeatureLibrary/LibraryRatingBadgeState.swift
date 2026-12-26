import CoreModel
import Foundation

public struct LibraryRatingBadgeState: Hashable, Sendable, ModelCopying {
  public var mark: String {
    (label.hasSuffix(".0") ? String(label.dropLast(2)) : label) + " ★"
  }
  public var label: String
  public var contentDescription: String
  public init(label: String, contentDescription: String) {
    self.label = label
    self.contentDescription = contentDescription
  }
}
internal func itemRatingBadgeState(_ rating: Int) -> LibraryRatingBadgeState {
  ratingBadgeState(rating)
}
public func ratingBadgeState(_ rating: Int) -> LibraryRatingBadgeState {
  let label = libraryOneDecimal(Double(Float(clamped(rating, 1, 10)) / 2))
  return LibraryRatingBadgeState(label: label, contentDescription: "Rated \(label)")
}
public func seriesAverageRatingBadgeState(_ ratings: [Int]) -> LibraryRatingBadgeState? {
  if ratings.isEmpty { return nil }
  let average = ratings.map { Double(clamped($0, 1, 10)) / 2 }.reduce(0, +) / Double(ratings.count)
  let label = libraryOneDecimal(average)
  return LibraryRatingBadgeState(
    label: "Avg \(label)", contentDescription: "Series average rating \(label)")
}
// Java formats the shortest decimal representation of the widened value, rounding ties up.
internal func libraryOneDecimal(_ value: Double) -> String {
  guard var decimal = Decimal(string: String(value), locale: Locale(identifier: "en_US_POSIX"))
  else { return String(value) }
  var rounded = Decimal()
  NSDecimalRound(&rounded, &decimal, 1, .plain)
  let text = NSDecimalNumber(decimal: rounded).stringValue
  return text.contains(".") ? text : text + ".0"
}

extension LibraryRatingBadgeState {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.label) == textKey(rhs.label)
      && textKey(lhs.contentDescription) == textKey(rhs.contentDescription)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.label))
    hasher.combine(textKey(self.contentDescription))
  }
}
