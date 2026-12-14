public enum ComicReadingDirection: String, CaseIterable, Hashable, Sendable {
  case ltr = "LTR"
  case rtl = "RTL"
  public var label: String { rawValue }
  public var wordsLabel: String { self == .ltr ? "Left to right" : "Right to left" }
}
