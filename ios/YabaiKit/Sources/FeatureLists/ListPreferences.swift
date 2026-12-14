import CoreDatabase
import CoreModel
import FeatureLibrary
import Foundation

public struct ListPreference: Hashable, Sendable, ModelCopying {
  public var pinnedAtEpochMillis: Int64?
  public var hidden: Bool
  public var openedAtEpochMillis: Int64
  public init(
    pinnedAtEpochMillis: Int64? = nil, hidden: Bool = false, openedAtEpochMillis: Int64 = 0
  ) {
    self.pinnedAtEpochMillis = pinnedAtEpochMillis
    self.hidden = hidden
    self.openedAtEpochMillis = openedAtEpochMillis
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.pinnedAtEpochMillis == rhs.pinnedAtEpochMillis && lhs.hidden == rhs.hidden
      && lhs.openedAtEpochMillis == rhs.openedAtEpochMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.pinnedAtEpochMillis)
    hasher.combine(self.hidden)
    hasher.combine(self.openedAtEpochMillis)
  }
}

public struct ListsPlaceChoice: Hashable, Sendable, ModelCopying {
  public var kind: ListsKind
  public var sort: ListsSort
  public var view: ListsView
  public init(kind: ListsKind, sort: ListsSort, view: ListsView) {
    self.kind = kind
    self.sort = sort
    self.view = view
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.kind == rhs.kind && lhs.sort == rhs.sort && lhs.view == rhs.view
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.kind)
    hasher.combine(self.sort)
    hasher.combine(self.view)
  }
}

public struct ListsShowing: Hashable, Sendable, ModelCopying {
  public var hideOthers: ModelOrderedSet<SourceType>
  public var hideEmpty: ModelOrderedSet<SourceType>
  public var hideCollections: Bool
  public var finished: ListsFinished
  public init(
    hideOthers: ModelOrderedSet<SourceType> = [], hideEmpty: ModelOrderedSet<SourceType> = [],
    hideCollections: Bool = false, finished: ListsFinished = .Fold
  ) {
    self.hideOthers = hideOthers
    self.hideEmpty = hideEmpty
    self.hideCollections = hideCollections
    self.finished = finished
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.hideOthers == rhs.hideOthers && lhs.hideEmpty == rhs.hideEmpty
      && lhs.hideCollections == rhs.hideCollections && lhs.finished == rhs.finished
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.hideOthers)
    hasher.combine(self.hideEmpty)
    hasher.combine(self.hideCollections)
    hasher.combine(self.finished)
  }
}

public struct ListsChoices: Hashable, Sendable, ModelCopying {
  public var places: ModelStringMap<ListsPlaceChoice>
  public var showing: ListsShowing
  public init(
    places: ModelStringMap<ListsPlaceChoice> = [:], showing: ListsShowing = ListsShowing()
  ) {
    self.places = places
    self.showing = showing
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.places == rhs.places && lhs.showing == rhs.showing
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.places)
    hasher.combine(self.showing)
  }
}

extension ListPreference { public var isPinned: Bool { pinnedAtEpochMillis != nil } }
public enum ListsKind: String, CaseIterable, Hashable, Sendable {
  case All, Smart, ReadingLists, Collections, MagicShelves, Shelves
  public var label: String {
    switch self {
    case .All: "All"
    case .Smart: "Smart"
    case .ReadingLists: "Reading lists"
    case .Collections: "Collections"
    case .MagicShelves: "Magic shelves"
    case .Shelves: "Shelves"
    }
  }
  public func matches(_ list: UserList) -> Bool {
    switch self {
    case .All: true
    case .Smart: list.isBuiltFromRules
    case .ReadingLists: list.kind == .ServerReadingList
    case .Collections: list.kind == .ServerCollection
    case .MagicShelves: list.kind == .ServerMagicShelf
    case .Shelves: list.kind == .ServerShelf
    }
  }
}
public enum ListsSort: String, CaseIterable, Hashable, Sendable {
  case Name, Recent, Size, Year
  public var label: String {
    switch self {
    case .Name: "Name"
    case .Recent: "Recently opened"
    case .Size: "Most books"
    case .Year: "Year"
    }
  }
  public var heading: String {
    switch self {
    case .Name: "A to Z"
    case .Year: "By year"
    default: label
    }
  }
}
public enum ListsView: String, CaseIterable, Hashable, Sendable { case Rows, Covers }
public enum ListsFinished: String, CaseIterable, Hashable, Sendable {
  case Fold, Hide, WithTheRest
  public var label: String {
    switch self {
    case .Fold: "At the end"
    case .Hide: "Hide"
    case .WithTheRest: "With the rest"
    }
  }
}
extension ListsChoices {
  public func placeChoice(_ filter: ListsFilter) -> ListsPlaceChoice {
    (places[filter.key]
      ?? ListsPlaceChoice(kind: .All, sort: filter == .Yours ? .Recent : .Name, view: .Covers)).copy
    { $0.view = .Covers }
  }
}
public protocol ListPreferencesStore: Sendable {
  var preferences: ModelFlow<ModelStringMap<ListPreference>> { get }
  var choices: ModelFlow<ListsChoices> { get }
  func setPinned(listIds: [String], pinned: Bool) async throws
  func setHidden(listIds: [String], hidden: Bool) async throws
  func markOpened(listId: String) async throws
  func setPlaceChoice(filter: ListsFilter, choice: ListsPlaceChoice) async throws
  func setShowing(showing: ListsShowing) async throws
}
public protocol ListsPreferencesDao: Sendable {
  associatedtype PreferencesObservation: AsyncSequence & Sendable
  where PreferencesObservation.Element == [ListPreferenceEntity]
  associatedtype SettingsObservation: AsyncSequence & Sendable
  where SettingsObservation.Element == [ListSettingEntity]
  func observePreferences() -> PreferencesObservation
  func observeSettings() -> SettingsObservation
  func setPinned(listIds: [String], pinned: Bool, atEpochMillis: Int64) async throws
  func setHidden(listIds: [String], hidden: Bool) async throws
  func markOpened(listId: String, atEpochMillis: Int64) async throws
  func upsertSetting(setting: ListSettingEntity) async throws
}
extension ListPreferenceDao: ListsPreferencesDao {}
public final class RoomListPreferencesStore<D: ListsPreferencesDao>: ListPreferencesStore {
  private let dao: D
  private let now: @Sendable () -> Int64
  public init(dao: D, now: @escaping @Sendable () -> Int64 = currentEpochMillis) {
    self.dao = dao
    self.now = now
  }
  public var preferences: ModelFlow<ModelStringMap<ListPreference>> {
    mapListsFlow(dao.observePreferences()) {
      ModelStringMap(
        $0.map {
          (
            $0.listId,
            ListPreference(
              pinnedAtEpochMillis: $0.pinnedAtEpochMillis, hidden: $0.hidden,
              openedAtEpochMillis: $0.openedAtEpochMillis)
          )
        })
    }
  }
  public var choices: ModelFlow<ListsChoices> {
    mapListsFlow(dao.observeSettings()) {
      decodeListsChoices(ModelStringMap($0.map { ($0.key, $0.value) }))
    }
  }
  public func setPinned(listIds: [String], pinned: Bool) async throws {
    let at = now()
    try await dao.setPinned(listIds: listIds, pinned: pinned, atEpochMillis: at)
  }
  public func setHidden(listIds: [String], hidden: Bool) async throws {
    try await dao.setHidden(listIds: listIds, hidden: hidden)
  }
  public func markOpened(listId: String) async throws {
    let at = now()
    try await dao.markOpened(listId: listId, atEpochMillis: at)
  }
  public func setPlaceChoice(filter: ListsFilter, choice: ListsPlaceChoice) async throws {
    let prefix = "place:\(filter.key):"
    try await dao.upsertSetting(
      setting: ListSettingEntity(key: prefix + "kind", value: choice.kind.rawValue))
    try await dao.upsertSetting(
      setting: ListSettingEntity(key: prefix + "sort", value: choice.sort.rawValue))
    try await dao.upsertSetting(
      setting: ListSettingEntity(key: prefix + "view", value: choice.view.rawValue))
  }
  public func setShowing(showing: ListsShowing) async throws {
    try await dao.upsertSetting(
      setting: ListSettingEntity(
        key: HideOthersKey, value: showing.hideOthers.map(\.rawValue).joined(separator: ",")))
    try await dao.upsertSetting(
      setting: ListSettingEntity(
        key: HideEmptyKey, value: showing.hideEmpty.map(\.rawValue).joined(separator: ",")))
    try await dao.upsertSetting(
      setting: ListSettingEntity(key: HideCollectionsKey, value: String(showing.hideCollections)))
    try await dao.upsertSetting(
      setting: ListSettingEntity(key: FinishedKey, value: showing.finished.rawValue))
  }
}
private let HideOthersKey = "show:hideOthers"
private let HideEmptyKey = "show:hideEmpty"
private let HideCollectionsKey = "show:hideCollections"
private let FinishedKey = "show:finished"
func decodeListsChoices(_ settings: ModelStringMap<String>) -> ListsChoices {
  let names = distinctText(
    settings.keys.filter { literalPrefix($0, "place:") }.map { key in
      let remainder = String(key.dropFirst(6))
      return remainder.range(of: ":", options: [.literal, .backwards]).map {
        String(remainder[..<$0.lowerBound])
      } ?? remainder
    })
  var places = ModelStringMap<ListsPlaceChoice>()
  for place in names {
    if let kind = settings["place:\(place):kind"].flatMap(ListsKind.init(rawValue:)),
      let sort = settings["place:\(place):sort"].flatMap(ListsSort.init(rawValue:)),
      let view = settings["place:\(place):view"].flatMap(ListsView.init(rawValue:))
    {
      places[place] = ListsPlaceChoice(kind: kind, sort: sort, view: view)
    }
  }
  func sources(_ key: String) -> ModelOrderedSet<SourceType> {
    ModelOrderedSet(
      (settings[key] ?? "").components(separatedBy: ",").compactMap(SourceType.init(rawValue:)))
  }
  return ListsChoices(
    places: places,
    showing: ListsShowing(
      hideOthers: sources(HideOthersKey), hideEmpty: sources(HideEmptyKey),
      hideCollections: settings[HideCollectionsKey].map { textEquals($0, "true") } == true,
      finished: settings[FinishedKey].flatMap(ListsFinished.init(rawValue:)) ?? .Fold))
}
