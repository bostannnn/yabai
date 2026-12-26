import CoreModel

public enum SourceStartMode: Hashable, Sendable {
  case firstLaunch, addSource, reconnect
}

extension SourceType {
  internal func startChoiceLine() -> String {
    profile.startChoiceLine
  }
}
