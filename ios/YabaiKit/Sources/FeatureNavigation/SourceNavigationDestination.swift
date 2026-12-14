import CoreModel

public enum SourceNavigationDestination: Hashable, Sendable {
  case source(sourceType: SourceType)
  case settings
  case journal
  case lists
  case addSource
}
