internal enum LibraryEmptyReason: Hashable, Sendable {
  case NoSearchMatches, NoFilterMatches, SourceUnreachable, SourceNotConnected, Empty
}
internal func libraryEmptyReason(
  searchActive: Bool, filtersActive: Bool, sourceUnreachable: Bool, sourceNotConnected: Bool = false
) -> LibraryEmptyReason {
  if searchActive { return .NoSearchMatches }
  if filtersActive { return .NoFilterMatches }
  if sourceNotConnected { return .SourceNotConnected }
  if sourceUnreachable { return .SourceUnreachable }
  return .Empty
}
