public enum PageTurnStyle: String, Hashable, Sendable, CaseIterable {
  case Slide, Curl
  public var label: String { rawValue }
}
