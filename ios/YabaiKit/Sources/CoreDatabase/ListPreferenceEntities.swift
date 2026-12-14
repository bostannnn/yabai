import CoreModel
import GRDB

public struct ListPreferenceEntity: Hashable, Sendable, Codable, FetchableRecord, PersistableRecord,
  ModelCopying
{
  public static let databaseTableName = "list_preferences"
  public var listId: String
  public var pinnedAtEpochMillis: Int64?
  public var hidden: Bool
  public var openedAtEpochMillis: Int64

  public init(
    listId: String,
    pinnedAtEpochMillis: Int64?,
    hidden: Bool,
    openedAtEpochMillis: Int64
  ) {
    self.listId = listId
    self.pinnedAtEpochMillis = pinnedAtEpochMillis
    self.hidden = hidden
    self.openedAtEpochMillis = openedAtEpochMillis
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.listId) == textKey(rhs.listId)
      && lhs.pinnedAtEpochMillis == rhs.pinnedAtEpochMillis
      && lhs.hidden == rhs.hidden
      && lhs.openedAtEpochMillis == rhs.openedAtEpochMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(listId))
    hasher.combine(pinnedAtEpochMillis)
    hasher.combine(hidden)
    hasher.combine(openedAtEpochMillis)
  }
}

public struct ListSettingEntity: Hashable, Sendable, Codable, FetchableRecord, PersistableRecord,
  ModelCopying
{
  public static let databaseTableName = "list_settings"
  public var key: String
  public var value: String

  public init(
    key: String,
    value: String
  ) {
    self.key = key
    self.value = value
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.key) == textKey(rhs.key)
      && textKey(lhs.value) == textKey(rhs.value)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(key))
    hasher.combine(textKey(value))
  }
}
