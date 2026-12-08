import CoreModel

public let NavigationServerSources: [SourceType] = SourceType.allCases.filter { $0 != .LOCAL }

public func navigationSources(
  sourceOrder: [SourceType], connectedServers: ModelOrderedSet<SourceType>
) -> [SourceType] {
  sourceOrder.filter { $0 == .LOCAL || connectedServers.contains($0) }
}

public func canAddNavigationSource(connectedServers: ModelOrderedSet<SourceType>) -> Bool {
  NavigationServerSources.contains { !connectedServers.contains($0) }
}

public func navigationConnectedServers(
  sessions: ModelOrderedMap<SourceType, Bool?>, lastConnectedSources: ModelOrderedSet<SourceType>?
) -> ModelOrderedSet<SourceType> {
  ModelOrderedSet(
    NavigationServerSources.filter { server in
      (sessions[server] ?? nil) ?? (lastConnectedSources?.contains(server) ?? true)
    })
}

public func knownConnectedServers(sessions: ModelOrderedMap<SourceType, Bool?>) -> ModelOrderedSet<
  SourceType
>? {
  guard NavigationServerSources.allSatisfy({ (sessions[$0] ?? nil) != nil }) else { return nil }
  return ModelOrderedSet(NavigationServerSources.filter { (sessions[$0] ?? nil) == true })
}
