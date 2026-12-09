import CoreModel
import CoreNetwork
import Foundation
import Testing

@testable import DataGrimmory

struct FixtureFailure: Error, CustomStringConvertible {
  let description: String
  init(_ description: String) { self.description = description }
}

/// Object fields retain their on-disk order. Equality ignores object field order, but never
/// array order (including the writer's map entries), or literal UTF-16 string differences.
indirect enum FixtureJSON: Equatable, Sendable, CustomStringConvertible {
  case null
  case bool(Bool)
  case number(String)
  case string(String)
  case array([FixtureJSON])
  case object([(String, FixtureJSON)])

  static func == (lhs: Self, rhs: Self) -> Bool {
    switch (lhs, rhs) {
    case (.null, .null): return true
    case (.bool(let a), .bool(let b)): return a == b
    case (.number(let a), .number(let b)):
      return Decimal(string: a, locale: Locale(identifier: "en_US_POSIX"))
        == Decimal(string: b, locale: Locale(identifier: "en_US_POSIX"))
    case (.string(let a), .string(let b)): return textEquals(a, b)
    case (.array(let a), .array(let b)): return a == b
    case (.object(let a), .object(let b)):
      return a.count == b.count
        && a.allSatisfy { key, value in
          b.first { textEquals($0.0, key) }?.1 == value
        }
    default: return false
    }
  }
  var fields: [(String, Self)] {
    get throws {
      guard case .object(let fields) = self else {
        throw FixtureFailure("Expected object, got \(self)")
      }
      return fields
    }
  }
  var elements: [Self] {
    get throws {
      guard case .array(let values) = self else {
        throw FixtureFailure("Expected array, got \(self)")
      }
      return values
    }
  }
  func field(_ key: String) throws -> Self {
    guard let value = try fields.first(where: { textEquals($0.0, key) })?.1 else {
      throw FixtureFailure("Missing field \(key) in \(self)")
    }
    return value
  }
  func value<T: FixtureValue>(_ key: String, _ type: T.Type = T.self) throws -> T {
    try T(fixture: field(key))
  }
  func requireType(_ name: String) throws {
    let tag: String = try value("type")
    guard textEquals(tag, name) else { throw FixtureFailure("Expected \(name), got type \(tag)") }
  }
  static func record(_ type: String, _ fields: [(String, Self)]) -> Self {
    .object(
      [("type", .string(type))] + fields.sorted { $0.0.utf16.lexicographicallyPrecedes($1.0.utf16) }
    )
  }
  var description: String {
    switch self {
    case .null: return "null"
    case .bool(let value): return String(value)
    case .number(let value): return value
    case .string(let value):
      // JSONEncoder escapes control characters so mismatch diagnostics remain unambiguous.
      return (try? String(decoding: JSONEncoder().encode(value), as: UTF8.self))
        ?? String(reflecting: value)
    case .array(let values): return "[" + values.map(\.description).joined(separator: ",") + "]"
    case .object(let fields):
      return "{"
        + fields.map { Self.string($0.0).description + ":" + $0.1.description }.joined(
          separator: ",") + "}"
    }
  }

  /// JSONDecoder's keyed containers discard order. Scan only container structure here and
  /// delegate scalar validation/unescaping to JSONDecoder; numbers keep their original lexeme.
  static func parse(_ data: Data) throws -> Self {
    var parser = OrderedJSONParser(bytes: Array(data))
    let result = try parser.value()
    parser.whitespace()
    guard parser.index == parser.bytes.count else { throw FixtureFailure("Trailing JSON data") }
    return result
  }
}

private struct OrderedJSONParser {
  let bytes: [UInt8]
  var index = 0
  mutating func whitespace() {
    while index < bytes.count && [9, 10, 13, 32].contains(bytes[index]) { index += 1 }
  }
  mutating func consume(_ byte: UInt8) -> Bool {
    whitespace()
    guard index < bytes.count, bytes[index] == byte else { return false }
    index += 1
    return true
  }
  mutating func value() throws -> FixtureJSON {
    whitespace()
    guard index < bytes.count else { throw FixtureFailure("Unexpected end of JSON") }
    if consume(123) {
      var fields: [(String, FixtureJSON)] = []
      if consume(125) { return .object(fields) }
      repeat {
        guard case .string(let key) = try value(), consume(58) else {
          throw FixtureFailure("Expected object key and colon")
        }
        guard !fields.contains(where: { textEquals($0.0, key) }) else {
          throw FixtureFailure("Duplicate JSON key: \(key)")
        }
        fields.append((key, try value()))
      } while consume(44)
      guard consume(125) else { throw FixtureFailure("Expected closing brace") }
      return .object(fields)
    }
    if consume(91) {
      var values: [FixtureJSON] = []
      if consume(93) { return .array(values) }
      repeat { values.append(try value()) } while consume(44)
      guard consume(93) else { throw FixtureFailure("Expected closing bracket") }
      return .array(values)
    }
    let start = index
    if bytes[index] == 34 {
      index += 1
      while index < bytes.count {
        let byte = bytes[index]
        index += 1
        if byte == 34 {
          return .string(try JSONDecoder().decode(String.self, from: Data(bytes[start..<index])))
        }
        if byte == 92 { index += 1 }
      }
      throw FixtureFailure("Unterminated JSON string")
    }
    while index < bytes.count && ![9, 10, 13, 32, 44, 93, 125].contains(bytes[index]) { index += 1 }
    let token = Data(bytes[start..<index])
    let text = String(decoding: token, as: UTF8.self)
    if text == "null" { return .null }
    if text == "true" { return .bool(true) }
    if text == "false" { return .bool(false) }
    _ = try JSONDecoder().decode(Decimal.self, from: token)
    return .number(text)
  }
}

protocol FixtureValue {
  init(fixture: FixtureJSON) throws
  var fixtureJSON: FixtureJSON { get }
}
protocol FixtureEnum: FixtureValue, RawRepresentable where RawValue == String {}
extension FixtureEnum {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType(String(describing: Self.self))
    let name: String = try fixture.value("name")
    guard let value = Self(rawValue: name), textEquals(value.rawValue, name) else {
      throw FixtureFailure("Unknown \(Self.self) entry: \(name)")
    }
    self = value
  }
  var fixtureJSON: FixtureJSON {
    .object([("type", .string(String(describing: Self.self))), ("name", .string(rawValue))])
  }
}
extension String: FixtureValue {
  init(fixture: FixtureJSON) throws {
    guard case .string(let value) = fixture else {
      throw FixtureFailure("Expected string, got \(fixture)")
    }
    self = value
  }
  var fixtureJSON: FixtureJSON { .string(self) }
}
extension Bool: FixtureValue {
  init(fixture: FixtureJSON) throws {
    guard case .bool(let value) = fixture else {
      throw FixtureFailure("Expected bool, got \(fixture)")
    }
    self = value
  }
  var fixtureJSON: FixtureJSON { .bool(self) }
}
protocol FixtureNumber: FixtureValue, LosslessStringConvertible {}
extension FixtureNumber {
  init(fixture: FixtureJSON) throws {
    guard case .number(let text) = fixture, let value = Self(text) else {
      throw FixtureFailure("Expected \(Self.self), got \(fixture)")
    }
    self = value
  }
  var fixtureJSON: FixtureJSON { .number(String(self)) }
}
extension Int: FixtureNumber {}
extension Int64: FixtureNumber {}
extension Double: FixtureNumber {}
extension Float: FixtureNumber {}
extension Optional: FixtureValue where Wrapped: FixtureValue {
  init(fixture: FixtureJSON) throws {
    self = fixture == .null ? nil : try Wrapped(fixture: fixture)
  }
  var fixtureJSON: FixtureJSON { map(\.fixtureJSON) ?? .null }
}
extension Array: FixtureValue where Element: FixtureValue {
  init(fixture: FixtureJSON) throws { self = try fixture.elements.map { try Element(fixture: $0) } }
  var fixtureJSON: FixtureJSON { .array(map(\.fixtureJSON)) }
}
extension ModelStringSet: FixtureValue {
  init(fixture: FixtureJSON) throws { self.init(try [String](fixture: fixture)) }
  var fixtureJSON: FixtureJSON { Array(self).fixtureJSON }
}
extension ModelOrderedSet: FixtureValue where Element: FixtureValue {
  init(fixture: FixtureJSON) throws { self.init(try [Element](fixture: fixture)) }
  var fixtureJSON: FixtureJSON { Array(self).fixtureJSON }
}
extension ModelStringMap: FixtureValue where Value: FixtureValue {
  init(fixture: FixtureJSON) throws {
    self.init(
      try fixture.field("entries").elements.map {
        (try $0.value("key", String.self), try $0.value("value", Value.self))
      })
  }
  var fixtureJSON: FixtureJSON {
    .object([
      (
        "entries",
        .array(map { .object([("key", $0.key.fixtureJSON), ("value", $0.value.fixtureJSON)]) })
      )
    ])
  }
}
extension ModelOrderedMap: FixtureValue where Key: FixtureValue, Value: FixtureValue {
  init(fixture: FixtureJSON) throws {
    self.init(
      try fixture.field("entries").elements.map {
        (try $0.value("key", Key.self), try $0.value("value", Value.self))
      })
  }
  var fixtureJSON: FixtureJSON {
    .object([
      (
        "entries",
        .array(map { .object([("key", $0.key.fixtureJSON), ("value", $0.value.fixtureJSON)]) })
      )
    ])
  }
}
extension Range: FixtureValue where Bound == Int {
  init(fixture: FixtureJSON) throws {
    let first: Int = try fixture.value("first")
    let last: Int = try fixture.value("last")
    guard last < Int.max, first <= last + 1 else {
      throw FixtureFailure("Invalid IntRange: \(fixture)")
    }
    self = first..<(last + 1)
  }
  var fixtureJSON: FixtureJSON {
    .object([("first", lowerBound.fixtureJSON), ("last", (upperBound - 1).fixtureJSON)])
  }
}

func fixtureURL(_ name: String) -> URL? {
  Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")
}
func fixtureExists(_ name: String) -> Bool { fixtureURL(name) != nil }
typealias FixtureHandler = (FixtureJSON) throws -> FixtureJSON

func fixtureHandler(_ function: String, in handlers: [String: FixtureHandler]) throws
  -> FixtureHandler
{
  guard let key = handlers.keys.first(where: { textEquals($0, function) }),
    let handler = handlers[key]
  else {
    throw FixtureFailure("Unknown fixture function: \(function)")
  }
  return handler
}

func runFixtures(
  _ file: String, handlers: [String: FixtureHandler],
  includeCase: (FixtureJSON) throws -> Bool = { _ in true }
) throws {
  guard let url = fixtureURL(file) else { throw FixtureFailure("Missing fixture: \(file).json") }
  let functions = try FixtureJSON.parse(Data(contentsOf: url)).field("functions").fields
  let names = functions.map(\.0)
  for missing in handlers.keys where !names.contains(where: { textEquals($0, missing) }) {
    Issue.record("\(file).json: missing function \(missing)")
  }
  for (function, cases) in functions {
    let handler: FixtureHandler
    do { handler = try fixtureHandler(function, in: handlers) } catch {
      Issue.record("\(file).json: \(error)")
      continue
    }
    let cases = try cases.elements
    #expect(!cases.isEmpty, "\(file).json / \(function): no cases")
    var seen = ModelStringSet()
    for testCase in cases {
      let name: String = try testCase.value("name")
      let label = "\(file).json / \(function) / \(name)"
      let inserted = seen.insert(name)
      #expect(inserted, "\(label): duplicate case name")
      do {
        let input = FixtureJSON.object(
          try testCase.field("input").fields + [("_caseName", try testCase.field("name"))])
        guard try includeCase(input) else { continue }
        let expected = try testCase.field("output")
        let actual: FixtureJSON
        do { actual = try handler(input) } catch is GrimmoryError {
          actual = .object([("error", .string("IllegalStateException"))])
        } catch is GrimmoryArgumentError {
          actual = .object([("error", .string("IllegalArgumentException"))])
        } catch is DecodingError {
          actual = .object([("error", .string("JsonDecodingException"))])
        } catch is GrimmoryJSONError {
          actual = .object([("error", .string("JsonDecodingException"))])
        }
        #expect(actual == expected, "\(label)\nKotlin: \(expected)\nSwift:  \(actual)")
      } catch {
        Issue.record("\(label): \(error)")
      }
    }
  }
}
