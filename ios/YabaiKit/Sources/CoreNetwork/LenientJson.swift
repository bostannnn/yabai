import Foundation

/// Shared JSON coders for source DTOs and manually decoded response bodies.
/// Synthesized Codable skips unknown keys, decodes absent optional properties as nil,
/// and omits nil properties on encoding. DTOs must implement Kotlin default values and
/// omission of non-nil default values themselves; a coder cannot infer those defaults.
/// Accepted platform deviation: Swift rejects quoted Ints ("7") and accepts 7.0,
/// unlike Kotlin; the three servers emit plain JSON numbers.
public enum LenientJson {
  public static func decoder() -> JSONDecoder { JSONDecoder() }
  public static func encoder() -> JSONEncoder { JSONEncoder() }
}
