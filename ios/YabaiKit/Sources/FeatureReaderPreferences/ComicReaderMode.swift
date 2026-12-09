public enum ComicReaderMode: String, CaseIterable, Hashable, Sendable {
  case paged = "Paged"
  case verticalScroll = "VerticalScroll"
  public var label: String { self == .paged ? "Paged" : "Scroll" }
}
