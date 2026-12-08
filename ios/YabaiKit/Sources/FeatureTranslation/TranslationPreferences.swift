import CoreCommon
import CoreModel

public struct TranslationPreferences: Hashable, Sendable, ModelCopying {
  public var targetLanguage: String?
  public var otherLanguage: String?
  public var openOnSelect: Bool
  public var provider: TranslationProvider
  public init(
    targetLanguage: String? = nil, otherLanguage: String? = nil, openOnSelect: Bool = true,
    provider: TranslationProvider = .Device
  ) {
    self.targetLanguage = targetLanguage
    self.otherLanguage = otherLanguage
    self.openOnSelect = openOnSelect
    self.provider = provider
  }
  public static func == (a: Self, b: Self) -> Bool {
    a.targetLanguage.map(textKey) == b.targetLanguage.map(textKey)
      && a.otherLanguage.map(textKey) == b.otherLanguage.map(textKey)
      && a.openOnSelect == b.openOnSelect && a.provider == b.provider
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(targetLanguage.map(textKey))
    hasher.combine(otherLanguage.map(textKey))
    hasher.combine(openOnSelect)
    hasher.combine(provider)
  }
}
public enum TranslationProvider: String, Hashable, Sendable { case Device, DeepL }

public protocol TranslationPreferencesStore: Sendable {
  var preferences: ModelFlow<TranslationPreferences> { get }
  func current() async throws -> TranslationPreferences
  func update(_ transform: @escaping @Sendable (TranslationPreferences) -> TranslationPreferences)
    async throws
}
extension TranslationPreferencesStore {
  public func current() async throws -> TranslationPreferences {
    var iterator = preferences.makeAsyncIterator()
    guard let value = try await iterator.next() else {
      try Task.checkCancellation()
      throw TranslationPreferencesError.emptyFlow
    }
    return value
  }
}
public enum TranslationPreferencesError: Error { case emptyFlow }

public final class PreferencesTranslationPreferencesStore: TranslationPreferencesStore {
  private let store: any PreferencesDataStore
  private let scope: TaskScope
  public init(store: any PreferencesDataStore, scope: TaskScope) {
    self.store = store
    self.scope = scope
  }
  public var preferences: ModelFlow<TranslationPreferences> {
    ModelFlow { [store, scope] in
      AsyncThrowingStream { continuation in
        let task = scope.launch {
          do {
            for try await values in store.data {
              try Task.checkCancellation()
              continuation.yield(Self.read(values))
            }
            continuation.finish()
          } catch { continuation.finish(throwing: error) }
        }
        continuation.onTermination = { _ in task.cancel() }
      }
    }
  }
  public func update(
    _ transform: @escaping @Sendable (TranslationPreferences) -> TranslationPreferences
  ) async throws {
    try await store.edit { values in
      let next = transform(Self.read(values.snapshot))
      values["target_language"] = next.targetLanguage.map(PreferenceValue.string)
      values["other_language"] = next.otherLanguage.map(PreferenceValue.string)
      values["open_on_select"] = .boolean(next.openOnSelect)
      values["provider"] = .string(next.provider.rawValue)
    }
  }
  private static func read(_ values: PreferencesSnapshot) -> TranslationPreferences {
    TranslationPreferences(
      targetLanguage: values.string("target_language"),
      otherLanguage: values.string("other_language"),
      openOnSelect: values.boolean("open_on_select") ?? true,
      provider: values.string("provider").flatMap(TranslationProvider.init(rawValue:)) ?? .Device)
  }
}
