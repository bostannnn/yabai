import CoreCommon
import CoreModel

public struct ReaderPageColorPick: Hashable, Sendable {
  public var name: String?
  public var isLoaded: Bool
  public init(name: String?, isLoaded: Bool) {
    self.name = name
    self.isLoaded = isLoaded
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.name.map(textKey) == rhs.name.map(textKey) && lhs.isLoaded == rhs.isLoaded
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(name.map(textKey))
    hasher.combine(isLoaded)
  }
}

public protocol ReaderPageColorPreferencesStore: Sendable {
  var pickFlow: CurrentValueFlow<ReaderPageColorPick> { get }
  func setLastPicked(name: String)
}

public final class UserDefaultsReaderPageColorPreferencesStore: ReaderPageColorPreferencesStore {
  public let pickFlow = CurrentValueFlow(ReaderPageColorPick(name: nil, isLoaded: false))
  private let dataStore: any PreferencesDataStore
  private let scope: TaskScope
  public init(
    dataStore: any PreferencesDataStore = UserDefaultsPreferencesDataStore(
      suiteName: "reader_page_color_preferences"),
    scope: TaskScope, ioRetryDelayMillis: Int64 = 1_000
  ) {
    self.dataStore = dataStore
    self.scope = scope
    let flow = pickFlow
    scope.launch {
      try await collectPreferences(dataStore: dataStore, ioRetryDelayMillis: ioRetryDelayMillis) {
        flow.set(ReaderPageColorPick(name: $0.string("last_picked"), isLoaded: true))
      }
    }
  }
  public func setLastPicked(name: String) {
    scope.launch { [dataStore] in
      try await dataStore.edit { $0["last_picked"] = .string(name) }
    }
  }
}

public final class InMemoryReaderPageColorPreferencesStore: ReaderPageColorPreferencesStore {
  public let pickFlow: CurrentValueFlow<ReaderPageColorPick>
  public init(name: String? = nil) {
    pickFlow = CurrentValueFlow(ReaderPageColorPick(name: name, isLoaded: true))
  }
  public func setLastPicked(name: String) {
    pickFlow.set(ReaderPageColorPick(name: name, isLoaded: true))
  }
}

public final class ReaderDisplayPreferences: Sendable {
  public let pageNumbers: any ReaderPageNumberPreferencesStore
  public let pageColor: any ReaderPageColorPreferencesStore
  public init(
    pageNumbers: any ReaderPageNumberPreferencesStore = InMemoryReaderPageNumberPreferencesStore(),
    pageColor: any ReaderPageColorPreferencesStore = InMemoryReaderPageColorPreferencesStore()
  ) {
    self.pageNumbers = pageNumbers
    self.pageColor = pageColor
  }
}

internal let READER_PAGE_COLOR_DATASTORE_NAME = "reader_page_color_preferences"
