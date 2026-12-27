import CoreModel

/// The clocks used by the drawer for one visit. Pinned state and membership
/// still come from the current catalog, even for an open list.
public struct ListsRecency: Sendable {
  private struct Times: Hashable, Sendable {
    let opened, touched, byItself: Int64
  }
  private var held = ModelStringMap<Times>()
  public init() {}

  func holding(_ list: UserList, preference: ListPreference?) -> Self {
    guard held[list.id] == nil else { return self }
    var next = self
    next.held[list.id] = Times(opened: openedAt(list, preference),
      touched: touchedAt(list, preference), byItself: touchedAt(list, nil))
    return next
  }

  func openedAt(_ list: UserList, _ preference: ListPreference?) -> Int64 {
    held[list.id]?.opened ?? max(preference?.openedAtEpochMillis ?? 0, list.lastOpenedAtEpochMillis)
  }

  func touchedAt(_ list: UserList, _ preference: ListPreference?) -> Int64 {
    if let times = held[list.id] { return preference == nil ? times.byItself : times.touched }
    return max(preference?.openedAtEpochMillis ?? 0, list.lastOpenedAtEpochMillis, list.updatedAtEpochMillis)
  }
}

/// Cache the derived catalog by input identity just like the route. An opening
/// itself never invalidates the displayed cells, only a new publication does.
@MainActor package final class ListsVisit {
  private var times = ListsRecency()
  private var source: ListsCatalog?
  private var drawer: ListsCatalog?

  package init() {}

  package func catalog(_ input: ListsCatalog, open: UserList?, stored: [UserList],
                       stalled: UserList, finished: UserList) -> ListsCatalog {
    if let open { times = times.holding(open, preference: input.preferences[open.id]) }
    if source === input, let drawer { return drawer }
    let own = orderedForScreen(stored, stalled, finished, recency: times)
    let result = input.holding(times, own: own)
    source = input
    drawer = result
    return result
  }
}
