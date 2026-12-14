import Foundation
// The SDK session has async methods but no Sendable annotation. Its cached reference and
// pair replacement are actor-owned; the framework performs each translation asynchronously.
@preconcurrency import Translation

/// The UI owns the system download prompt and its SwiftUI translation task.
public protocol TranslationModelPreparer: Sendable {
  func prepare(source: Locale.Language, target: Locale.Language) async throws
}

public enum TranslationEngineError: Error, Sendable {
  case removalUnsupported
}

/// The actor serializes the synchronous pair replacement, just as ML Kit's translator lock does.
public actor AppleTranslationEngine: TranslationEngine {
  private let preparer: any TranslationModelPreparer
  private var openPair: (String, String)?
  private var openTranslator: Translation.TranslationSession?

  public init(preparer: any TranslationModelPreparer) { self.preparer = preparer }

  public nonisolated static func tag(for language: Locale.Language) -> String? {
    guard let code = language.languageCode else { return nil }
    return code.identifier(.alpha2) ?? code.identifier
  }
  public nonisolated static func language(for tag: String) -> Locale.Language {
    Locale.Language(identifier: tag)
  }
  public nonisolated static func tags(for languages: [Locale.Language]) -> Set<String> {
    Set(languages.compactMap { tag(for: $0) })
  }
  public nonisolated func supportedLanguages() async -> Set<String> {
    Self.tags(for: await LanguageAvailability().supportedLanguages)
  }
  public nonisolated func downloadedLanguages() async throws -> Set<String> {
    let availability = LanguageAvailability()
    let tags = Self.tags(for: await availability.supportedLanguages)
    var result: Set<String> = [TranslationLanguages.BUILT_IN]
    for tag in tags where tag != TranslationLanguages.BUILT_IN {
      try Task.checkCancellation()
      if await availability.status(from: Self.language(for: tag), to: Self.language(for: "en"))
        == .installed
      {
        result.insert(tag)
      }
    }
    try Task.checkCancellation()
    return result
  }
  public func download(tag: String) async throws {
    if tag == TranslationLanguages.BUILT_IN { return }
    try await preparer.prepare(source: Self.language(for: tag), target: Self.language(for: "en"))
  }
  public func delete(tag: String) async throws {
    if tag == TranslationLanguages.BUILT_IN { return }
    throw TranslationEngineError.removalUnsupported
  }
  public func translate(text: String, from: String, to: String) async throws -> String {
    let translator: Translation.TranslationSession
    if let pair = openPair, pair.0 == from, pair.1 == to, let existing = openTranslator {
      translator = existing
    } else {
      openTranslator?.cancel()
      translator = Translation.TranslationSession(
        installedSource: Self.language(for: from), target: Self.language(for: to))
      openTranslator = translator
      openPair = (from, to)
    }
    return try await translator.translate(text).targetText
  }
}
