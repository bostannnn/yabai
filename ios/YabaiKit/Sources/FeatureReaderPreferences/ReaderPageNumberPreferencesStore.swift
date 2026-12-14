import CoreCommon
import CoreModel

public protocol ReaderPageNumberPreferencesStore: Sendable {
  var isVisibleFlow: CurrentValueFlow<Bool> { get }
  func setVisible(visible: Bool)
}

public final class UserDefaultsReaderPageNumberPreferencesStore: ReaderPageNumberPreferencesStore {
  public let isVisibleFlow = CurrentValueFlow(true)
  private let dataStore: any PreferencesDataStore
  private let scope: TaskScope
  public init(
    dataStore: any PreferencesDataStore = UserDefaultsPreferencesDataStore(
      suiteName: "reader_page_number_preferences"),
    scope: TaskScope, ioRetryDelayMillis: Int64 = 1_000
  ) {
    self.dataStore = dataStore
    self.scope = scope
    let flow = isVisibleFlow
    scope.launch {
      try await collectPreferences(dataStore: dataStore, ioRetryDelayMillis: ioRetryDelayMillis) {
        flow.set($0.boolean("page_number_visible") ?? true)
      }
    }
  }
  public func setVisible(visible: Bool) {
    scope.launch { [dataStore] in
      try await dataStore.edit { $0["page_number_visible"] = .boolean(visible) }
    }
  }
}

public final class InMemoryReaderPageNumberPreferencesStore: ReaderPageNumberPreferencesStore {
  public let isVisibleFlow: CurrentValueFlow<Bool>
  public init(visible: Bool = true) { isVisibleFlow = CurrentValueFlow(visible) }
  public func setVisible(visible: Bool) { isVisibleFlow.set(visible) }
}

internal let READER_PAGE_NUMBER_DATASTORE_NAME = "reader_page_number_preferences"
