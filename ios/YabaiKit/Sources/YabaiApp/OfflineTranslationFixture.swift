#if DEBUG && targetEnvironment(simulator)
import CoreCommon
import CoreModel
import DataRepository
import FeatureTranslation
import Foundation

/// Deterministic service inputs for the generated Harbour Lights EPUB only.
/// The real reader, selection, translation session and share sheet run unmodified.
final class OfflineTranslationFixture: TranslationEngine, TranslationPreferencesStore, SessionSecureStorage {
  enum Mode: String { case device, quota, interrupted }
  // Short sentences fit inside Readium’s bounded context on either side of the selection.
  static let paragraph = "A bell rings in the harbour. The ferry leaves at dawn. The captain waves. The tide rises."
  private let mode: Mode
  private let values: CurrentValueFlow<TranslationPreferences>

  static var setup: (Mode, UUID)? {
    let process = ProcessInfo.processInfo
    guard process.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("Loop QA Catalog ") == true,
      let raw = process.environment["YABAI_TRANSLATION_CASE"], let mode = Mode(rawValue: raw),
      let id = process.environment["YABAI_TRANSLATION_ID"].flatMap(UUID.init(uuidString:)),
      SyntheticLibrarySeeder.count(in: process.arguments) != nil
    else { return nil }
    return (mode, id)
  }

  static func install(in config: inout YabaiAppConfiguration) {
    guard let (mode, id) = setup else { return }
    let folder = "LoopTranslation-" + id.uuidString
    config.applicationSupport.appendPathComponent(folder)
    config.documents.appendPathComponent(folder)
    config.caches.appendPathComponent(folder)
    config.suiteName = { folder + "." + $0 }
    config.secureStorage = OfflineTranslationFixture(mode)
    config.configureSession = {
      $0.protocolClasses = [OfflineTranslationProtocol.self]
      $0.urlCache = nil
      $0.httpCookieStorage = nil
      $0.urlCredentialStorage = nil
    }
  }

  private init(_ mode: Mode) {
    self.mode = mode
    values = CurrentValueFlow(.init(targetLanguage: mode == .interrupted ? "it" : "fr",
                                    provider: mode == .quota ? .DeepL : .Device))
  }
  var preferences: ModelFlow<TranslationPreferences> { values.flow }
  func update(_ transform: @escaping @Sendable (TranslationPreferences) -> TranslationPreferences)
    async throws
  { values.update { $0 = transform($0) } }

  func read(account: String) throws -> Data? {
    account == "deepl_key" && mode == .quota ? Data("offline-fixture".utf8) : nil
  }
  func write(account: String, data: Data) throws { throw URLError(.notConnectedToInternet) }
  func delete(account: String) throws {}
  func supportedLanguages() async -> Set<String> { ["en", "fr", "it"] }
  func downloadedLanguages() async throws -> Set<String> { ["en", "fr"] }
  func download(tag: String) async throws { throw URLError(.networkConnectionLost) }
  func delete(tag: String) async throws { throw URLError(.unsupportedURL) }
  func translate(text: String, from: String, to: String) async throws -> String {
    guard from == "en", to == "fr" else { throw URLError(.unsupportedURL) }
    let key = text.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
      .trimmingCharacters(in: .punctuationCharacters)
    let words = [
      "a": "une", "bell": "cloche", "rings": "sonne", "in": "dans", "the": "le",
      "harbour": "port", "ferry": "bac", "leaves": "part", "at": "à", "dawn": "aube",
      "captain": "capitaine", "waves": "salue", "tide": "marée", "rises": "monte",
      "a bell rings in the harbour": "Une cloche sonne dans le port.",
      "the ferry leaves at dawn": "Le bac part à l’aube.",
      "the captain waves": "Le capitaine salue.",
      "the tide rises": "La marée monte.",
    ]
    if let result = words[key] { return result }
    // A clipped locator may omit a word boundary next to its highlight.
    let excerpt = key.filter(\.isLetter)
    if excerpt.count >= 8 {
      let matches = words.filter { sentence, _ in
        let letters = sentence.filter(\.isLetter)
        return letters.count >= 8 && (letters.contains(excerpt) || excerpt.contains(letters))
      }
      if matches.count == 1, let result = matches.first?.value { return result }
    }
    throw URLError(.cannotDecodeContentData)
  }
}

/// The URL loading system never forwards requests from this fixture to the network.
final class OfflineTranslationProtocol: URLProtocol {
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func stopLoading() {}
  override func startLoading() {
    guard let url = request.url, url.path == "/v2/translate",
      let response = HTTPURLResponse(url: url, statusCode: 456, httpVersion: nil, headerFields: nil)
    else {
      client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
      return
    }
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocolDidFinishLoading(self)
  }
}
#endif
