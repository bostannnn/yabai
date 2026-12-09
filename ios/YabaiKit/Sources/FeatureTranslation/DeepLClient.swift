import CoreModel
import CoreNetwork
import Foundation

public enum DeepLFailure: String, Hashable, Sendable {
  case Unreachable, KeyRefused, LimitReached, LanguageMissing, Other
}
public struct DeepLException: Error, Sendable {
  public let failure: DeepLFailure
  public let message: String
  public let cause: (any Error)?
  public init(_ failure: DeepLFailure, message: String? = nil, cause: (any Error)? = nil) {
    self.failure = failure
    self.message = message ?? failure.rawValue
    self.cause = cause
  }
}
public struct DeepLUsage: Hashable, Sendable {
  public var used: Int64
  public var limit: Int64
  public init(used: Int64, limit: Int64) {
    self.used = used
    self.limit = limit
  }
}
public enum DeepLLanguages {
  private static let supported: Set<String> = [
    "ar", "bg", "cs", "da", "de", "el", "en", "es", "et", "fi", "fr", "hu", "id", "it", "ja",
    "ko", "lt", "lv", "nl", "no", "pl", "pt", "ro", "ru", "sk", "sl", "sv", "tr", "uk", "zh",
  ]
  public static func supports(_ tag: String) -> Bool { supported.contains(tag) }
  public static func source(_ tag: String) -> String { tag == "no" ? "NB" : rootUpper(tag) }
  public static func target(_ tag: String) -> String {
    switch tag {
    case "en": "EN-US"
    case "pt": "PT-BR"
    case "zh": "ZH-HANS"
    case "no": "NB"
    default: rootUpper(tag)
    }
  }
}
public final class DeepLClient: Sendable {
  private let httpClient: URLSession
  public init(httpClient: URLSession) { self.httpClient = httpClient }
  public func usage(key: String) async throws -> DeepLUsage {
    let data = try await call(request(key: key, path: "usage"))
    let body = try LenientJson.decoder().decode(UsageBody.self, from: data)
    return DeepLUsage(used: body.characterCount, limit: body.characterLimit)
  }
  public func translate(
    key: String, texts: [String], from: String, to: String, context: String? = nil
  ) async throws -> [String] {
    guard DeepLLanguages.supports(from), DeepLLanguages.supports(to) else {
      throw DeepLException(.LanguageMissing)
    }
    var request = try request(key: key, path: "translate")
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try LenientJson.encoder().encode(
      TranslateBody(
        text: texts, sourceLang: DeepLLanguages.source(from), targetLang: DeepLLanguages.target(to),
        context: context))
    let data = try await call(request)
    let translated = try LenientJson.decoder().decode(TranslationsBody.self, from: data)
      .translations.map(\.text)
    guard translated.count == texts.count else {
      throw DeepLException(.Other, message: "DeepL answered \(translated.count) of \(texts.count)")
    }
    return translated
  }
  private func request(key: String, path: String) throws -> URLRequest {
    guard let url = URL(string: "\(Self.host(key))/v2/\(path)") else { throw URLError(.badURL) }
    var request = URLRequest(url: url)
    request.setValue("DeepL-Auth-Key \(key)", forHTTPHeaderField: "Authorization")
    return request
  }
  private func call(_ request: URLRequest) async throws -> Data {
    do {
      // Ordinary Ktor calls buffer the entire body before returning the response.
      let (data, response) = try await httpClient.data(for: request)
      try Task.checkCancellation()
      if let response = response as? HTTPURLResponse, !(200..<300).contains(response.statusCode) {
        throw Self.statusError(response.statusCode)
      }
      return data
    } catch {
      try Task.checkCancellation()
      if let error = error as? URLError {
        if error.code == .cancelled { throw CancellationError() }
        throw DeepLException(.Unreachable, message: error.localizedDescription, cause: error)
      }
      throw error
    }
  }
  private static func statusError(_ status: Int) -> DeepLException {
    let failure: DeepLFailure
    switch status {
    case 401, 403: failure = .KeyRefused
    case 456: failure = .LimitReached
    case 429, 500, 502, 503, 504, 529: failure = .Unreachable
    default: failure = .Other
    }
    return DeepLException(failure, message: "DeepL answered \(status)")
  }
  public static func isFreeKey(_ key: String) -> Bool {
    trimmed(key).utf16.suffix(3).elementsEqual(":fx".utf16)
  }
  public static func host(_ key: String) -> String {
    isFreeKey(key) ? "https://api-free.deepl.com" : "https://api.deepl.com"
  }

  private struct UsageBody: Decodable {
    let characterCount: Int64
    let characterLimit: Int64
    enum CodingKeys: String, CodingKey {
      case characterCount = "character_count"
      case characterLimit = "character_limit"
    }
    init(from decoder: any Decoder) throws {
      let values = try decoder.container(keyedBy: CodingKeys.self)
      characterCount =
        values.contains(.characterCount)
        ? try values.decode(Int64.self, forKey: .characterCount) : 0
      characterLimit =
        values.contains(.characterLimit)
        ? try values.decode(Int64.self, forKey: .characterLimit) : 0
    }
  }
  private struct TranslateBody: Encodable {
    let text: [String]
    let sourceLang: String
    let targetLang: String
    let context: String?
    enum CodingKeys: String, CodingKey {
      case text, context
      case sourceLang = "source_lang"
      case targetLang = "target_lang"
    }
  }
  private struct TranslationsBody: Decodable {
    let translations: [TranslatedText]
    enum CodingKeys: String, CodingKey { case translations }
    init(from decoder: any Decoder) throws {
      let values = try decoder.container(keyedBy: CodingKeys.self)
      translations =
        values.contains(.translations)
        ? try values.decode([TranslatedText].self, forKey: .translations) : []
    }
  }
  private struct TranslatedText: Decodable { let text: String }
}
