import CoreCommon
import CoreModel
import Foundation

public struct SourceNavigationPreferences: Hashable, Sendable {
  public var sourceOrder: [SourceType]
  public init(sourceOrder: [SourceType] = SourceType.allCases) { self.sourceOrder = sourceOrder }
  public var startupSource: SourceType { sourceOrder.first ?? SourceType.allCases.first ?? .LOCAL }
}

public protocol SourceNavigationPreferencesStore: Sendable {
  var preferencesFlow: CurrentValueFlow<SourceNavigationPreferences> { get }
  func setSourceOrder(sourceOrder: [SourceType]) async throws
  func lastConnectedSources() -> ModelOrderedSet<SourceType>?
  func setLastConnectedSources(sources: ModelOrderedSet<SourceType>)
}

extension SourceNavigationPreferencesStore {
  public func lastConnectedSources() -> ModelOrderedSet<SourceType>? { nil }
  public func setLastConnectedSources(sources: ModelOrderedSet<SourceType>) {}
}

public final class UserDefaultsSourceNavigationPreferencesStore: SourceNavigationPreferencesStore {
  public let preferencesFlow: CurrentValueFlow<SourceNavigationPreferences>
  private let dataStore: any PreferencesDataStore
  private let startupPreferences: any StartupPreferences
  // Kotlin's atomic latest snapshot is deliberately distinct from the asynchronously published flow.
  private let latestPreferences: CurrentValueFlow<SourceNavigationPreferences>
  public init(
    dataStore: any PreferencesDataStore = UserDefaultsPreferencesDataStore(
      suiteName: "unified_reader_source_navigation_preferences"),
    startupPreferences: any StartupPreferences = UserDefaultsStartupPreferences(
      suiteName: "unified_reader_source_navigation_startup_preferences"),
    scope: TaskScope, ioRetryDelayMillis: Int64 = 1_000
  ) {
    self.dataStore = dataStore
    self.startupPreferences = startupPreferences
    let snapshot = loadStartupSourceNavigationPreferences(startupPreferences: startupPreferences)
    preferencesFlow = CurrentValueFlow(snapshot)
    latestPreferences = CurrentValueFlow(snapshot)
    let flow = preferencesFlow
    let latest = latestPreferences
    scope.launch {
      let receive: @Sendable (SourceNavigationPreferences) -> Void = { preferences in
        latest.set(preferences)
        writeStartupSourceNavigationPreferences(
          startupPreferences: startupPreferences, preferences: preferences)
        flow.set(preferences)
      }
      while true {
        do {
          for try await snapshot in dataStore.data {
            try Task.checkCancellation()
            receive(
              SourceNavigationPreferences(
                sourceOrder: parseSourceOrder(snapshot.string(KEY_SOURCE_ORDER))))
          }
          return
        } catch {
          try Task.checkCancellation()
          guard error is PreferencesIOError else { throw error }
          receive(loadStartupSourceNavigationPreferences(startupPreferences: startupPreferences))
          if ioRetryDelayMillis > 0 { try await Task.sleep(for: .milliseconds(ioRetryDelayMillis)) }
        }
      }
    }
  }
  public func setSourceOrder(sourceOrder: [SourceType]) async throws {
    try await dataStore.edit { $0[KEY_SOURCE_ORDER] = .string(serializeSourceOrder(sourceOrder)) }
    let preferences = SourceNavigationPreferences(sourceOrder: normalizeSourceOrder(sourceOrder))
    latestPreferences.set(preferences)
    writeStartupSourceNavigationPreferences(
      startupPreferences: startupPreferences, preferences: preferences)
  }
  public func lastConnectedSources() -> ModelOrderedSet<SourceType>? {
    startupPreferences.getString(KEY_CONNECTED_SOURCES).map { ModelOrderedSet(parseSources($0)) }
  }
  public func setLastConnectedSources(sources: ModelOrderedSet<SourceType>) {
    let serialized = SourceType.allCases.filter { sources.contains($0) }.map(\.rawValue).joined(
      separator: ",")
    startupPreferences.putStringApplied(serialized, forKey: KEY_CONNECTED_SOURCES)
  }
}

public func loadStartupSourceNavigationPreferences(
  startupPreferences: any StartupPreferences = UserDefaultsStartupPreferences(
    suiteName: "unified_reader_source_navigation_startup_preferences")
) -> SourceNavigationPreferences {
  SourceNavigationPreferences(
    sourceOrder: parseSourceOrder(startupPreferences.getString(KEY_SOURCE_ORDER)))
}

internal func writeStartupSourceNavigationPreferences(
  startupPreferences: any StartupPreferences, preferences: SourceNavigationPreferences
) {
  startupPreferences.putStringCommitted(
    serializeSourceOrder(preferences.sourceOrder), forKey: KEY_SOURCE_ORDER)
}

internal func normalizeSourceOrder(_ sourceOrder: some Sequence<SourceType>) -> [SourceType] {
  Array(ModelOrderedSet(Array(sourceOrder) + SourceType.allCases))
}
private func parseSourceOrder(_ value: String?) -> [SourceType] {
  guard let value = nonblank(value) else { return SourceType.allCases }
  return normalizeSourceOrder(parseSources(value))
}
private func parseSources(_ value: String) -> [SourceType] {
  value.components(separatedBy: ",").map(trimmed).filter { !$0.isEmpty }.compactMap { name in
    SourceType.allCases.first { textEquals($0.rawValue, name) }
  }
}
private func serializeSourceOrder(_ order: [SourceType]) -> String {
  normalizeSourceOrder(order).map(\.rawValue).joined(separator: ",")
}

internal let SOURCE_NAVIGATION_PREFERENCES_DATASTORE_NAME =
  "unified_reader_source_navigation_preferences"
internal let SOURCE_NAVIGATION_STARTUP_PREFERENCES_NAME =
  "unified_reader_source_navigation_startup_preferences"
internal let SOURCE_NAVIGATION_PREFERENCES_IO_RETRY_DELAY_MILLIS: Int64 = 1_000
internal let KEY_SOURCE_ORDER = "source_order"
internal let KEY_CONNECTED_SOURCES = "connected_sources"
