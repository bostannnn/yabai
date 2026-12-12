import CoreCommon
import CoreModel
import Foundation
import Synchronization

public struct TranslationState: Hashable, Sendable, ModelCopying {
  public var loaded: Bool
  public var supported: Set<String>
  public var downloaded: Set<String>
  public var downloading: Set<String>
  public var failed: Set<String>
  public var preferences: TranslationPreferences
  public var deviceLanguage: String?
  public var deepL: DeepLState
  public var preferencesLoaded: Bool
  public init(
    loaded: Bool = false, supported: Set<String> = [], downloaded: Set<String> = [],
    downloading: Set<String> = [], failed: Set<String> = [],
    preferences: TranslationPreferences = TranslationPreferences(), deviceLanguage: String? = nil,
    deepL: DeepLState = DeepLState(), preferencesLoaded: Bool = false
  ) {
    self.loaded = loaded
    self.supported = supported
    self.downloaded = downloaded
    self.downloading = downloading
    self.failed = failed
    self.preferences = preferences
    self.deviceLanguage = deviceLanguage
    self.deepL = deepL
    self.preferencesLoaded = preferencesLoaded
  }
  public var ready: Bool { loaded && preferencesLoaded && deepL.loaded }
  public var provider: TranslationProvider {
    preferences.provider == .DeepL && deepL.hasKey ? .DeepL : .Device
  }
  public func usesDeepL(from: String, to: String) -> Bool {
    provider == .DeepL && DeepLLanguages.supports(from) && DeepLLanguages.supports(to)
  }
  public var yourLanguage: String {
    preferences.targetLanguage ?? deviceLanguage ?? TranslationLanguages.BUILT_IN
  }
}
public struct SelectionTranslationResult: Hashable, Sendable {
  public var translation: String
  public var sentence: String?
  public var by: TranslationProvider
  public var fallback: DeepLFailure?
  public init(
    translation: String, sentence: String?, by: TranslationProvider, fallback: DeepLFailure? = nil
  ) {
    self.translation = translation
    self.sentence = sentence
    self.by = by
    self.fallback = fallback
  }
  public static func == (a: Self, b: Self) -> Bool {
    textEquals(a.translation, b.translation) && a.sentence.map(textKey) == b.sentence.map(textKey)
      && a.by == b.by && a.fallback == b.fallback
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(translation))
    hasher.combine(sentence.map(textKey))
    hasher.combine(by)
    hasher.combine(fallback)
  }
}
public final class TranslationService: Sendable {
  private let engine: any TranslationEngine
  private let preferencesStore: any TranslationPreferencesStore
  private let scope: TaskScope
  private let deviceLocale: @Sendable () -> Locale
  public let deepL: DeepLAccount?
  public let state: CurrentValueFlow<TranslationState>
  private struct Lifecycle {
    var started = false
    var readingPreferences = false
  }
  private let lifecycle = Mutex(Lifecycle())
  public init(
    engine: any TranslationEngine, preferencesStore: any TranslationPreferencesStore,
    scope: TaskScope, deepLClient: DeepLClient? = nil, deepLKeyStore: (any DeepLKeyStore)? = nil,
    deviceLocale: @escaping @Sendable () -> Locale = { .current }
  ) {
    self.engine = engine
    self.preferencesStore = preferencesStore
    self.scope = scope
    self.deviceLocale = deviceLocale
    if let deepLClient, let deepLKeyStore {
      deepL = DeepLAccount(client: deepLClient, keyStore: deepLKeyStore, scope: scope) { provider in
        try await preferencesStore.update { $0.copy { $0.provider = provider } }
      }
    } else {
      deepL = nil
    }
    state = CurrentValueFlow(TranslationState(deepL: DeepLState(loaded: deepL == nil)))
  }
  public func startPreferences() {
    guard
      lifecycle.withLock({
        if $0.readingPreferences { return false }
        $0.readingPreferences = true
        return true
      })
    else { return }
    scope.launch { [self] in
      for try await preferences in preferencesStore.preferences {
        try Task.checkCancellation()
        state.update {
          $0.preferences = preferences
          $0.preferencesLoaded = true
        }
      }
    }
    if let account = deepL {
      account.start()
      scope.launch { [self] in
        for try await deepL in account.state {
          try Task.checkCancellation()
          state.update { $0.deepL = deepL }
        }
      }
    }
  }
  public func start() {
    guard
      lifecycle.withLock({
        if $0.started { return false }
        $0.started = true
        return true
      })
    else { return }
    startPreferences()
    scope.launch { [self] in
      let supported = await engine.supportedLanguages()
      try Task.checkCancellation()
      state.update {
        $0.supported = supported
        $0.deviceLanguage = TranslationLanguages.normalize(
          deviceLocale().identifier, supported: supported)
      }
      try await refreshDownloaded()
    }
  }
  /// iOS can remove models in Settings while this service remains alive.
  public func refreshInstalledLanguages() {
    let current = state.value
    // On first appearance start() already refreshes after supported-language discovery.
    // An earlier independent read could mark the service ready with no supported tags.
    if !current.loaded && current.supported.isEmpty {
      start()
      return
    }
    scope.launch { [self] in try await refreshDownloaded() }
  }
  public func normalize(_ tag: String?) -> String? {
    TranslationLanguages.normalize(tag, supported: state.value.supported)
  }
  public func download(tag: String) {
    var launch = false
    state.update {
      guard !$0.downloading.contains(tag), !$0.downloaded.contains(tag) else { return }
      $0.downloading.insert(tag)
      $0.failed.remove(tag)
      launch = true
    }
    guard launch else { return }
    scope.launch { [self] in
      let result = try await runSuspendCatching {
        do { try await engine.download(tag: tag) } catch {
          try Task.checkCancellation()
          throw error
        }
      }
      try await refreshDownloaded()
      state.update {
        $0.downloading.remove(tag)
        if case .failure = result { $0.failed.insert(tag) }
      }
    }
  }
  public func remove(tag: String) {
    if tag == TranslationLanguages.BUILT_IN { return }
    scope.launch { [self] in
      _ = try await runSuspendCatching {
        do { try await engine.delete(tag: tag) } catch {
          try Task.checkCancellation()
          throw error
        }
      }
      try await refreshDownloaded()
    }
  }
  public func updatePreferences(
    _ change: @escaping @Sendable (TranslationPreferences) -> TranslationPreferences
  ) {
    scope.launch { [preferencesStore] in try await preferencesStore.update(change) }
  }
  public func rememberPick(from: String, to: String) {
    let yours = state.value.yourLanguage
    if textEquals(to, yours) { return }
    scope.launch { [preferencesStore] in
      try await preferencesStore.update { preferences in
        preferences.copy {
          if textEquals(from, yours) { $0.otherLanguage = to } else { $0.targetLanguage = to }
        }
      }
    }
  }
  public func translateSelection(text: String, sentence: String?, from: String, to: String)
    async throws -> SelectionTranslationResult
  {
    var fallback: DeepLFailure?
    if let account = deepL, state.value.provider == .DeepL {
      do {
        let translated = try await account.translate(
          texts: [text, sentence].compactMap { $0 }, from: from, to: to, context: sentence)
        // DeepLClient has already checked the count; still use checked access at this boundary.
        guard let first = translated.first else { throw DeepLException(.Other) }
        return SelectionTranslationResult(
          translation: first, sentence: translated.dropFirst().first, by: .DeepL)
      } catch let error as DeepLException {
        try Task.checkCancellation()
        let onTablet = state.value.downloaded
        if !onTablet.contains(from) || !onTablet.contains(to) { throw error }
        fallback = error.failure
      }
    }
    let translation = try await engine.translate(text: text, from: from, to: to)
    let sentenceTranslation: String?
    if let sentence {
      sentenceTranslation = try await engine.translate(text: sentence, from: from, to: to)
    } else {
      sentenceTranslation = nil
    }
    return SelectionTranslationResult(
      translation: translation, sentence: sentenceTranslation, by: .Device, fallback: fallback)
  }
  private func refreshDownloaded() async throws {
    let result = try await runSuspendCatching {
      do { return try await engine.downloadedLanguages() } catch {
        try Task.checkCancellation()
        throw error
      }
    }
    guard case .success(let downloaded) = result else { return }
    try Task.checkCancellation()
    state.update {
      $0.loaded = true
      $0.downloaded = downloaded
    }
  }
}
