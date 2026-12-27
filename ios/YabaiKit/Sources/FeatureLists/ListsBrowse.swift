import CoreModel
import FeatureLibrary
import Foundation
import YabaiUI

public struct ListsServerRow: Hashable, Sendable, ModelCopying {
  public var filter: ListsFilter
  public var count: Int
  public var lists: [UserList]
  public init(filter: ListsFilter, count: Int, lists: [UserList]) {
    self.filter = filter
    self.count = count
    self.lists = lists
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.filter == rhs.filter && lhs.count == rhs.count && lhs.lists == rhs.lists
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.filter)
    hasher.combine(self.count)
    hasher.combine(self.lists)
  }
}

public struct ListsOverview: Hashable, Sendable, ModelCopying {
  public var pinned: [UserList]
  public var yours: [UserList]
  public var servers: [ListsServerRow]
  public var hiddenCount: Int
  public init(pinned: [UserList], yours: [UserList], servers: [ListsServerRow], hiddenCount: Int) {
    self.pinned = pinned
    self.yours = yours
    self.servers = servers
    self.hiddenCount = hiddenCount
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.pinned == rhs.pinned && lhs.yours == rhs.yours && lhs.servers == rhs.servers
      && lhs.hiddenCount == rhs.hiddenCount
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.pinned)
    hasher.combine(self.yours)
    hasher.combine(self.servers)
    hasher.combine(self.hiddenCount)
  }
}

public struct ListsGroup: Hashable, Sendable, ModelCopying {
  public var letter: String?
  public var lists: [UserList]
  public init(letter: String?, lists: [UserList]) {
    self.letter = letter
    self.lists = lists
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.letter.map(textKey) == rhs.letter.map(textKey) && lhs.lists == rhs.lists
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.letter.map(textKey))
    hasher.combine(self.lists)
  }
}

public struct ListsPlacePage: Hashable, Sendable, ModelCopying {
  public var filter: ListsFilter
  public var choice: ListsPlaceChoice
  public var kinds: [ListsPair<ListsKind, Int>]
  public var sorts: [ListsSort]
  public var recent: [UserList]
  public var heading: String
  public var count: Int
  public var groups: [ListsGroup]
  public var finished: [UserList]
  public var hidden: [UserList]
  public var letters: ModelStringSet?
  public init(
    filter: ListsFilter, choice: ListsPlaceChoice, kinds: [ListsPair<ListsKind, Int>],
    sorts: [ListsSort], recent: [UserList], heading: String, count: Int, groups: [ListsGroup],
    finished: [UserList], hidden: [UserList], letters: ModelStringSet?
  ) {
    self.filter = filter
    self.choice = choice
    self.kinds = kinds
    self.sorts = sorts
    self.recent = recent
    self.heading = heading
    self.count = count
    self.groups = groups
    self.finished = finished
    self.hidden = hidden
    self.letters = letters
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.filter == rhs.filter && lhs.choice == rhs.choice && lhs.kinds == rhs.kinds
      && lhs.sorts == rhs.sorts && lhs.recent == rhs.recent
      && textKey(lhs.heading) == textKey(rhs.heading) && lhs.count == rhs.count
      && lhs.groups == rhs.groups && lhs.finished == rhs.finished && lhs.hidden == rhs.hidden
      && lhs.letters == rhs.letters
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.filter)
    hasher.combine(self.choice)
    hasher.combine(self.kinds)
    hasher.combine(self.sorts)
    hasher.combine(self.recent)
    hasher.combine(textKey(self.heading))
    hasher.combine(self.count)
    hasher.combine(self.groups)
    hasher.combine(self.finished)
    hasher.combine(self.hidden)
    hasher.combine(self.letters)
  }
}

public struct ListsFoundBook: Hashable, Sendable, ModelCopying {
  public var entry: UserListEntry
  public var lists: [UserList]
  public init(entry: UserListEntry, lists: [UserList]) {
    self.entry = entry
    self.lists = lists
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.entry == rhs.entry && lhs.lists == rhs.lists
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.entry)
    hasher.combine(self.lists)
  }
}

public struct ListsSearchResult: Hashable, Sendable, ModelCopying {
  public var lists: [UserList]
  public var books: [ListsFoundBook]
  public init(lists: [UserList], books: [ListsFoundBook]) {
    self.lists = lists
    self.books = books
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.lists == rhs.lists && lhs.books == rhs.books
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.lists)
    hasher.combine(self.books)
  }
}

public enum ListsFilter: Hashable, Sendable {
  case All, Yours
  case Server(SourceType)
  public var key: String {
    switch self {
    case .All: "all"
    case .Yours: "yours"
    case .Server(let s): "server:\(s.rawValue)"
    }
  }
  public var sourceType: SourceType? { if case .Server(let s) = self { s } else { nil } }
  public static func fromKey(_ key: String?) -> ListsFilter {
    if let key, textEquals(key, "yours") { return .Yours }
    if let key, literalPrefix(key, "server:"),
      let s = SourceType(rawValue: String(key.dropFirst(7)))
    {
      return .Server(s)
    }
    return .All
  }
  public func label() -> String {
    switch self {
    case .All: "All"
    case .Yours: "Your lists"
    case .Server(let s): s.displayName()
    }
  }
}
public let RecentLimit = 6
public let FoundBookLimit = 60
public final class ListsCatalog: Sendable {
  public let own: [UserList], server: [UserList]
  public let preferences: ModelStringMap<ListPreference>
  public let showing: ListsShowing
  public let progressByItemId: ModelStringMap<ItemProgressSummary>
  public let servers: [SourceType]
  private let recency: ListsRecency

  func holding(_ times: ListsRecency, own: [UserList]? = nil) -> ListsCatalog {
    ListsCatalog(own: own ?? self.own, server: server, preferences: preferences, showing: showing,
                 progressByItemId: progressByItemId, sourceOrder: servers, recency: times)
  }

  public init(
    own: [UserList], server: [UserList], preferences: ModelStringMap<ListPreference>,
    showing: ListsShowing, progressByItemId: ModelStringMap<ItemProgressSummary>,
    sourceOrder: [SourceType] = SourceType.allCases, recency: ListsRecency = .init()
  ) {
    self.recency = recency
    self.own = own.filter { !$0.kind.worksItselfOut || !$0.entries.isEmpty }
    self.server = server
    self.preferences = preferences
    self.showing = showing
    self.progressByItemId = progressByItemId
    servers = server.compactMap { $0.server?.sourceType }.inRailOrder(sourceOrder)
  }
  public func preference(_ list: UserList) -> ListPreference {
    preferences[list.id] ?? ListPreference()
  }
  public func isLeftOut(_ list: UserList) -> Bool {
    preference(list).hidden || list.isLeftOutBy(showing)
  }
  public func isFinished(_ list: UserList) -> Bool {
    list.kind != .Finished && !list.entries.isEmpty
      && list.entries.allSatisfy { progressByItemId[$0.itemId]?.isFinished == true }
  }
  public func openedAt(_ list: UserList) -> Int64 {
    recency.openedAt(list, preference(list))
  }
  public func listsOf(_ filter: ListsFilter) -> [UserList] {
    switch filter {
    case .All: own + server
    case .Yours: own
    case .Server(let s): server.filter { $0.server?.sourceType == s }
    }
  }
  public func visibleOf(_ filter: ListsFilter) -> [UserList] {
    listsOf(filter).filter { !isLeftOut($0) }
  }
  /// The lists the drawer shows whose name holds the words, by name.
  package func named(_ query: String) -> [UserList] {
    let needle = ListsSearchNeedle(query)
    return visibleOf(.All).filter { needle.matches($0.name) }.sorted(by: byName)
  }
  public var places: [ListsPair<ListsFilter, Int?>] {
    [ListsPair(.All, nil), ListsPair(.Yours, visibleOf(.Yours).count)]
      + servers.map { ListsPair(.Server($0), visibleOf(.Server($0)).count) }
  }
  public func overview() throws -> ListsOverview {
    let pinned = visibleOf(.All).filter { preference($0).isPinned }.sorted {
      (preference($0).pinnedAtEpochMillis ?? 0) < (preference($1).pinnedAtEpochMillis ?? 0)
    }
    let ids = ModelStringSet(pinned.map(\.id))
    func inRow(_ list: UserList) -> Bool {
      !ids.contains(list.id) && (showing.finished == .WithTheRest || !isFinished(list))
    }
    let rows = servers.compactMap { source -> ListsServerRow? in
      let filter = ListsFilter.Server(source)
      let shown = visibleOf(filter)
      if shown.isEmpty { return nil }
      let candidates = shown.filter(inRow)
      let opened = candidates.filter { openedAt($0) > 0 }.sorted { openedAt($0) > openedAt($1) }
      let openedSet = Set(opened)
      let rest = candidates.filter { !openedSet.contains($0) }.sorted(by: byName)
      return ListsServerRow(
        filter: filter, count: shown.count, lists: opened + rest)
    }
    return ListsOverview(
      pinned: pinned, yours: visibleOf(.Yours).filter(inRow), servers: rows,
      hiddenCount: listsOf(.All).filter(isLeftOut).count)
  }
  public func placePage(_ filter: ListsFilter, _ choice: ListsPlaceChoice) -> ListsPlacePage {
    let all = listsOf(filter)
    let visible = all.filter { !isLeftOut($0) }
    let offered: [ListsKind] =
      filter == .Yours ? [.Smart] : [.ReadingLists, .Collections, .MagicShelves, .Shelves]
    let present = offered.filter { kind in visible.contains(where: kind.matches) }
    let kinds =
      present.count >= 2 || (filter == .Yours && !present.isEmpty)
      ? [ListsPair(ListsKind.All, visible.count)]
        + present.map { kind in ListsPair(kind, visible.filter(kind.matches).count) } : []
    let kind = choice.kind == .All || present.contains(choice.kind) ? choice.kind : .All
    let sorts: [ListsSort] =
      [.Name, .Recent, .Size] + (visible.contains { $0.startYear != nil } ? [.Year] : [])
    let sort = sorts.contains(choice.sort) ? choice.sort : .Name
    let inKind = visible.filter(kind.matches)
    let finished = showing.finished == .WithTheRest ? [] : inKind.filter(isFinished)
    let open = showing.finished == .WithTheRest ? inKind : inKind.filter { !isFinished($0) }
    let sorted = sortLists(open, sort, filter)
    let groups: [ListsGroup]
    if sort == .Name {
      var byLetter = ModelStringMap<[UserList]>()
      let last = sorted.filter { $0.kind == .Finished }
      for list in sorted where list.kind != .Finished {
        byLetter[AppLetterStripDefaults.letterOf(list.name), default: []].append(list)
      }
      groups = AppLetterStripDefaults.lettersFor(present: ModelStringSet(byLetter.keys)).compactMap
      { letter in byLetter[letter].map { ListsGroup(letter: letter, lists: $0) } }
        + (last.isEmpty ? [] : [ListsGroup(letter: nil, lists: last)])
    } else {
      groups = [ListsGroup(letter: nil, lists: sorted)]
    }
    return ListsPlacePage(
      filter: filter, choice: ListsPlaceChoice(kind: kind, sort: sort, view: choice.view),
      kinds: kinds, sorts: sorts,
      recent: sort == .Recent
        ? []
        : Array(
          open.filter { openedAt($0) > 0 }.sorted { openedAt($0) > openedAt($1) }.prefix(
            RecentLimit)), heading: sort.heading, count: sorted.count, groups: groups,
      finished: showing.finished == .Fold ? finished : [],
      hidden: all.filter(kind.matches).filter(isLeftOut),
      letters: sort == .Name && sorted.count > AppLetterStripDefaults.minimumCount
        ? ModelStringSet(groups.compactMap(\.letter)) : nil)
  }
  func sortLists(_ lists: [UserList], _ sort: ListsSort, _ filter: ListsFilter) -> [UserList] {
    sortOthers(lists.filter { $0.kind != .Finished }, sort, filter) + lists.filter { $0.kind == .Finished }
  }
  private func sortOthers(_ lists: [UserList], _ sort: ListsSort, _ filter: ListsFilter) -> [UserList] {
    switch sort {
    case .Name: return lists.sorted(by: byName)
    case .Recent:
      if filter == .Yours {
        let built = lists.filter { $0.kind == .WantToRead || $0.kind == .Stalled }
        let set = Set(lists.filter { $0.kind == .WantToRead || $0.kind == .Stalled })
        return built
          + lists.filter { !set.contains($0) }.sorted {
            recency.touchedAt($0, preference($0)) > recency.touchedAt($1, preference($1))
          }
      }
      return lists.sorted {
        openedAt($0) != openedAt($1) ? openedAt($0) > openedAt($1) : byName($0, $1)
      }
    case .Size:
      return lists.sorted {
        $0.entries.count != $1.entries.count ? $0.entries.count > $1.entries.count : byName($0, $1)
      }
    case .Year:
      return lists.sorted {
        $0.startYear != $1.startYear
          ? ($0.startYear ?? Int.max) < ($1.startYear ?? Int.max) : byName($0, $1)
      }
    }
  }
  public func search(_ query: String, _ filter: ListsFilter) -> ListsSearchResult {
    let value = trimmed(query)
    if value.isEmpty { return ListsSearchResult(lists: [], books: []) }
    let needle = ListsSearchNeedle(value)
    let scope = visibleOf(filter)
    var found = ModelStringMap<ListsFoundBook>()
    var membership = ModelStringMap<ModelStringSet>()
    for list in scope {
      for entry in list.entries
      where needle.matches(entry.title) || entry.primaryText.map(needle.matches) == true
      {
        if membership[entry.itemId, default: []].insert(list.id) {
          found[entry.itemId, default: ListsFoundBook(entry: entry, lists: [])].lists.append(list)
        }
      }
    }
    return ListsSearchResult(
      lists: scope.filter { needle.matches($0.name) }.sorted(by: byName),
      books: Array(
        found.values.sorted { caseInsensitiveCompare($0.entry.title, $1.entry.title) < 0 }.prefix(
          FoundBookLimit)))
  }
}
private func byName(_ a: UserList, _ b: UserList) -> Bool {
  caseInsensitiveCompare(a.name, b.name) < 0
}
extension UserList {
  public func isLeftOutBy(_ showing: ListsShowing) -> Bool {
    guard let server else { return false }
    return (!server.isOwned && showing.hideOthers.contains(server.sourceType))
      || (entries.isEmpty && showing.hideEmpty.contains(server.sourceType))
      || (kind == .ServerCollection && showing.hideCollections)
  }
  public func rowLine(
    _ progressByItemId: ModelStringMap<ItemProgressSummary>, withKind: Bool = true
  ) -> String {
    let count = entries.count
    let read = entries.filter { progressByItemId[$0.itemId]?.isFinished == true }.count
    let books = rootLower(bookCountLabel(entries.count))
    let parts: [String?]
    switch kind {
    case .ServerReadingList:
      parts = [
        withKind ? "Reading list" : nil,
        read > 0 ? "\(read) of \(count) read" : count == 1 ? "1 issue" : "\(count) issues",
        yearsLabel(),
      ]
    case .ServerCollection: parts = [withKind ? "Collection" : nil, "\(count) series"]
    case .ServerMagicShelf: parts = [withKind ? "Magic shelf" : nil, books]
    case .ServerShelf: parts = [withKind ? "Shelf" : nil, books, read > 0 ? "\(read) read" : nil]
    default: parts = [tileCaption(read: read)]
    }
    return firstCharCase(parts.compactMap { $0 }.joined(separator: " · "), upper: true)
  }
  public func yearsLabel() -> String? {
    guard let startYear else { return nil }
    if let endYear, endYear > startYear { return "\(startYear)–\(endYear)" }
    return String(startYear)
  }
  public func readFraction(_ progressByItemId: ModelStringMap<ItemProgressSummary>) -> Float? {
    readFraction(read: finishedForTile(progressByItemId))
  }
  func readFraction(read: Int) -> Float? {
    guard isReadingOrder, !entries.isEmpty else { return nil }
    return read > 0 && read < entries.count ? Float(read) / Float(entries.count) : nil
  }
  public func placeCaption(_ progressByItemId: ModelStringMap<ItemProgressSummary>) -> String {
    "\(server?.sourceType.displayName() ?? "This device") · \(firstCharCase(tileCaption(progressByItemId),upper: false))"
  }
}
extension ListsFoundBook {
  public func whereLine() -> String {
    whereLine { list in
      (list.sortedEntries().firstIndex { textEquals($0.itemId, entry.itemId) } ?? -1) + 1
    }
  }
  func whereLine(position: (UserList) -> Int) -> String {
    "In "
      + lists.map { list in
        list.isReadingOrder
          ? "\(list.name), \(position(list)) of \(list.entries.count)"
          : list.name
      }.joined(separator: " · ")
  }
}
