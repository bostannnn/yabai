import CoreModel
import GRDB

public struct LibraryTagChoiceEntity: Hashable, Sendable, Codable, FetchableRecord,
  PersistableRecord, ModelCopying
{
  public static let databaseTableName = "library_tag_choices"
  public var sourceType: String
  public var field: String
  public var tagKey: String
  public var kind: String
  public var region: String?
  public var chosenAtEpochMillis: Int64

  public init(
    sourceType: String,
    field: String,
    tagKey: String,
    kind: String,
    region: String?,
    chosenAtEpochMillis: Int64
  ) {
    self.sourceType = sourceType
    self.field = field
    self.tagKey = tagKey
    self.kind = kind
    self.region = region
    self.chosenAtEpochMillis = chosenAtEpochMillis
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.field) == textKey(rhs.field)
      && textKey(lhs.tagKey) == textKey(rhs.tagKey)
      && textKey(lhs.kind) == textKey(rhs.kind)
      && lhs.region.map(textKey) == rhs.region.map(textKey)
      && lhs.chosenAtEpochMillis == rhs.chosenAtEpochMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(field))
    hasher.combine(textKey(tagKey))
    hasher.combine(textKey(kind))
    hasher.combine(region.map(textKey))
    hasher.combine(chosenAtEpochMillis)
  }
}
