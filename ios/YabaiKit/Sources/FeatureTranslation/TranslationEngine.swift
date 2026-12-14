import Foundation

public protocol TranslationEngine: Sendable {
  func supportedLanguages() async -> Set<String>
  func downloadedLanguages() async throws -> Set<String>
  func download(tag: String) async throws
  func delete(tag: String) async throws
  func translate(text: String, from: String, to: String) async throws -> String
}
