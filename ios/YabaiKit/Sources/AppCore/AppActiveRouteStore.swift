import CoreCommon
import CoreModel
import Foundation
import Synchronization

public struct AppActiveRouteSnapshot: Hashable, Sendable {
  public var topLevel: TopLevelDestination
  public var selectedSource: SourceType
  public var selectedSeriesKeys: ModelOrderedMap<SourceType, String>
  public var readerItemId: String?
  public var readerFormat: FormatType?
  public var readerFallbackItem: ReadableItem?

  public init(
    topLevel: TopLevelDestination, selectedSource: SourceType,
    selectedSeriesKeys: ModelOrderedMap<SourceType, String> = [:],
    readerItemId: String? = nil, readerFormat: FormatType? = nil, readerFallbackItem: ReadableItem? = nil
  ) {
    self.topLevel = topLevel
    self.selectedSource = selectedSource
    self.selectedSeriesKeys = selectedSeriesKeys
    self.readerItemId = readerItemId
    self.readerFormat = readerFormat
    self.readerFallbackItem = readerFallbackItem
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.topLevel == rhs.topLevel && lhs.selectedSource == rhs.selectedSource
      && lhs.selectedSeriesKeys.count == rhs.selectedSeriesKeys.count
      && lhs.selectedSeriesKeys.allSatisfy { source, key in
        rhs.selectedSeriesKeys[source].map { textEquals($0, key) } == true
      }
      && lhs.readerItemId.map(textKey) == rhs.readerItemId.map(textKey)
      && lhs.readerFormat == rhs.readerFormat && lhs.readerFallbackItem == rhs.readerFallbackItem
  }
}

public protocol AppActiveRouteStore: Sendable {
  func restore() -> AppActiveRouteSnapshot?
  func save(snapshot: AppActiveRouteSnapshot)
}

public final class SharedPreferencesAppActiveRouteStore: AppActiveRouteStore {
  private let preferences: any StartupPreferences
  private let latestSnapshot: Mutex<AppActiveRouteSnapshot?>

  public init(
    preferences: any StartupPreferences = UserDefaultsStartupPreferences(suiteName: "unified_reader_active_route")
  ) {
    self.preferences = preferences
    latestSnapshot = Mutex(Self.loadSnapshot(preferences))
  }

  public func restore() -> AppActiveRouteSnapshot? { latestSnapshot.withLock { $0 } }

  public func save(snapshot: AppActiveRouteSnapshot) {
    latestSnapshot.withLock { latest in
      guard snapshot != latest else { return }
      writeSnapshot(snapshot)
      latest = snapshot
    }
  }

  private static func seriesKey(_ source: SourceType) -> String { "selected_series_key_\(source.rawValue)" }

  private static func loadSnapshot(_ preferences: any StartupPreferences) -> AppActiveRouteSnapshot? {
    guard preferences.getBoolean("has_snapshot") == true,
      let top: TopLevelDestination = enumValueOrNull(preferences.getString("top_level")),
      let source: SourceType = enumValueOrNull(preferences.getString("selected_source"))
    else { return nil }
    var keys = ModelOrderedMap<SourceType, String>()
    for source in SourceType.allCases { keys[source] = preferences.getString(seriesKey(source)) }
    return AppActiveRouteSnapshot(
      topLevel: top, selectedSource: source, selectedSeriesKeys: keys,
      readerItemId: preferences.getString("reader_item_id"),
      readerFormat: enumValueOrNull(preferences.getString("reader_format")),
      readerFallbackItem: preferences.getString("reader_fallback_item").flatMap(toReadableItemOrNull))
  }

  private func writeSnapshot(_ snapshot: AppActiveRouteSnapshot) {
    var edit = StartupPreferencesEdit([
      .putBoolean(key: "has_snapshot", value: true),
      .putString(key: "top_level", value: snapshot.topLevel.rawValue),
      .putString(key: "selected_source", value: snapshot.selectedSource.rawValue),
    ])
    func putNullableString(_ key: String, _ value: String?) {
      edit.changes.append(value.map { .putString(key: key, value: $0) } ?? .remove(key: key))
    }
    for source in SourceType.allCases {
      putNullableString(Self.seriesKey(source), snapshot.selectedSeriesKeys[source])
    }
    putNullableString("reader_item_id", snapshot.readerItemId)
    putNullableString("reader_format", snapshot.readerFormat?.rawValue)
    putNullableString("reader_fallback_item", snapshot.readerFallbackItem?.toPersistedJson())
    preferences.apply(edit)
  }
}

private func enumValueOrNull<T: RawRepresentable & CaseIterable>(_ name: String?) -> T?
where T.RawValue == String {
  guard let name else { return nil }
  return T.allCases.first { textEquals($0.rawValue, name) }
}

private typealias JSONObject = [String: Any]
private func nullable(_ value: Any?) -> Any { value ?? NSNull() }

extension ReadableItem {
  // This is the route's own JSON schema. New catalog fields don't automatically join it.
  fileprivate func toPersistedJson() -> String? {
    let object: JSONObject = [
      "id": id, "sourceType": sourceType.rawValue, "libraryId": libraryId,
      "remoteId": nullable(remoteId), "isLocalImport": isLocalImport,
      "remoteFileId": nullable(remoteFileId), "remoteFileType": nullable(remoteFileType),
      "title": title, "format": format.rawValue, "kind": kind.rawValue,
      "pageCount": nullable(pageCount), "coverUrl": nullable(coverUrl),
      "seriesCoverUrl": nullable(seriesCoverUrl), "description": nullable(description),
      "addedAtEpochMillis": nullable(addedAtEpochMillis), "issueCount": nullable(issueCount),
      "bookMetadata": nullable(bookMetadata?.toJson()), "comicMetadata": nullable(comicMetadata?.toJson()),
    ]
    guard let data = try? JSONSerialization.data(withJSONObject: object) else { return nil }
    return String(decoding: data, as: UTF8.self)
  }
}

private func toReadableItemOrNull(_ encoded: String) -> ReadableItem? {
  guard let json = try? JSONSerialization.jsonObject(with: Data(encoded.utf8)) as? JSONObject,
    let id = json.string("id"), let source: SourceType = enumValueOrNull(json.string("sourceType")),
    let libraryId = json.string("libraryId"), let title = json.string("title"),
    let format: FormatType = enumValueOrNull(json.string("format"))
  else { return nil }
  return ReadableItem(
    id: id, sourceType: source, libraryId: libraryId, remoteId: json.string("remoteId"),
    isLocalImport: json.string("isLocalImport").map { textEquals(rootLower($0), "true") } ?? false,
    remoteFileId: json.string("remoteFileId"), remoteFileType: json.string("remoteFileType"),
    title: title, format: format, kind: enumValueOrNull(json.string("kind")),
    pageCount: json.int("pageCount"), coverUrl: json.string("coverUrl"),
    seriesCoverUrl: json.string("seriesCoverUrl"), description: json.string("description"),
    addedAtEpochMillis: json.long("addedAtEpochMillis"), issueCount: json.int("issueCount"),
    bookMetadata: (json["bookMetadata"] as? JSONObject)?.toBookMetadata(),
    comicMetadata: (json["comicMetadata"] as? JSONObject)?.toComicMetadata())
}

extension BookMetadata {
  fileprivate func toJson() -> JSONObject {
    ["author": nullable(author), "authors": authors, "seriesName": nullable(seriesName),
     "publishers": publishers, "genres": genres, "tags": tags, "languages": languages]
  }
}

extension ComicMetadata {
  fileprivate func toJson() -> JSONObject {
    ["series": nullable(series), "issueTitle": nullable(issueTitle), "volume": nullable(volume),
     "issueNumber": nullable(issueNumber), "writers": writers, "pencillers": pencillers,
     "publishers": publishers, "genres": genres, "tags": tags, "languages": languages]
  }
}

private extension Dictionary where Key == String, Value == Any {
  func toBookMetadata() -> BookMetadata {
    BookMetadata(
      author: string("author"), authors: strings("authors"), seriesName: string("seriesName"),
      publishers: strings("publishers"), genres: strings("genres"), tags: strings("tags"),
      languages: strings("languages"))
  }

  func toComicMetadata() -> ComicMetadata {
    ComicMetadata(
      series: string("series"), issueTitle: string("issueTitle"), volume: string("volume"),
      issueNumber: string("issueNumber"), writers: strings("writers"), pencillers: strings("pencillers"),
      publishers: strings("publishers"), genres: strings("genres"), tags: strings("tags"),
      languages: strings("languages"))
  }

  func string(_ key: String) -> String? {
    guard let value = self[key], !(value is NSNull) else { return nil }
    return nonblank(jsonString(value))
  }

  func number(_ key: String) -> NSNumber? {
    guard let value = self[key], !(value is NSNull) else { return nil }
    if let number = value as? NSNumber {
      return CFGetTypeID(number) == CFBooleanGetTypeID() ? 0 : number
    }
    return NSNumber(value: Double(trimmed(value as? String ?? "")) ?? 0)
  }

  // JSONObject converts numeric strings through Double. Java clamps floating-point
  // conversions but narrows a stored integer to its low 32 bits.
  func int(_ key: String) -> Int? {
    guard let value = number(key) else { return nil }
    return CFNumberIsFloatType(value) ? kotlinInt(value.doubleValue) : Int(value.int32Value)
  }

  func long(_ key: String) -> Int64? {
    guard let value = number(key) else { return nil }
    if CFNumberIsFloatType(value) {
      if value.doubleValue.isNaN { return 0 }
      if value.doubleValue >= Double(Int64.max) { return .max }
      if value.doubleValue <= Double(Int64.min) { return .min }
    }
    return value.int64Value
  }

  func strings(_ key: String) -> [String] {
    (self[key] as? [Any] ?? []).compactMap { nonblank(jsonString($0)) }
  }
}

private func jsonString(_ value: Any) -> String {
  if let text = value as? String { return text }
  if let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() {
    return String(number.boolValue)
  }
  if value is NSNull { return "null" }
  if JSONSerialization.isValidJSONObject(value),
    let data = try? JSONSerialization.data(withJSONObject: value)
  { return String(decoding: data, as: UTF8.self) }
  return String(describing: value)
}
