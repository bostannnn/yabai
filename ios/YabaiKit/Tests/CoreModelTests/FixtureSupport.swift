import Foundation
import Testing
@testable import CoreModel

struct FixtureFailure: Error, CustomStringConvertible {
  let description: String
  init(_ description: String) { self.description = description }
}

/// Object fields retain their on-disk order. Equality ignores object field order, but never
/// array order (including the writer's map entries), or literal UTF-16 string differences.
indirect enum FixtureJSON: Equatable, Sendable, CustomStringConvertible {
  case null, bool(Bool), number(String), string(String), array([FixtureJSON])
  case object([(String, FixtureJSON)])

  static func == (lhs: Self, rhs: Self) -> Bool {
    switch (lhs, rhs) {
    case (.null, .null): return true
    case let (.bool(a), .bool(b)): return a == b
    case let (.number(a), .number(b)):
      return Decimal(string: a, locale: Locale(identifier: "en_US_POSIX"))
        == Decimal(string: b, locale: Locale(identifier: "en_US_POSIX"))
    case let (.string(a), .string(b)): return textEquals(a, b)
    case let (.array(a), .array(b)): return a == b
    case let (.object(a), .object(b)):
      return a.count == b.count && a.allSatisfy { key, value in
        b.first { textEquals($0.0, key) }?.1 == value
      }
    default: return false
    }
  }
  var fields: [(String, Self)] {
    get throws {
      guard case let .object(fields) = self else { throw FixtureFailure("Expected object, got \(self)") }
      return fields
    }
  }
  var elements: [Self] {
    get throws {
      guard case let .array(values) = self else { throw FixtureFailure("Expected array, got \(self)") }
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
    .object([("type", .string(type))] + fields.sorted { textLess($0.0, $1.0) })
  }
  var description: String {
    switch self {
    case .null: return "null"
    case let .bool(value): return String(value)
    case let .number(value): return value
    case let .string(value):
      // JSONEncoder escapes control characters so mismatch diagnostics remain unambiguous.
      return (try? String(decoding: JSONEncoder().encode(value), as: UTF8.self)) ?? String(reflecting: value)
    case let .array(values): return "[" + values.map(\.description).joined(separator: ",") + "]"
    case let .object(fields):
      return "{" + fields.map { Self.string($0.0).description + ":" + $0.1.description }.joined(separator: ",") + "}"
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
        guard case let .string(key) = try value(), consume(58) else {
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
        if byte == 34 { return .string(try JSONDecoder().decode(String.self, from: Data(bytes[start..<index]))) }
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
    guard case let .string(value) = fixture else { throw FixtureFailure("Expected string, got \(fixture)") }
    self = value
  }
  var fixtureJSON: FixtureJSON { .string(self) }
}
extension Bool: FixtureValue {
  init(fixture: FixtureJSON) throws {
    guard case let .bool(value) = fixture else { throw FixtureFailure("Expected bool, got \(fixture)") }
    self = value
  }
  var fixtureJSON: FixtureJSON { .bool(self) }
}
protocol FixtureNumber: FixtureValue, LosslessStringConvertible {}
extension FixtureNumber {
  init(fixture: FixtureJSON) throws {
    guard case let .number(text) = fixture, let value = Self(text) else {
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
  init(fixture: FixtureJSON) throws { self = fixture == .null ? nil : try Wrapped(fixture: fixture) }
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
    self.init(try fixture.field("entries").elements.map { (try $0.value("key", String.self), try $0.value("value", Value.self)) })
  }
  var fixtureJSON: FixtureJSON {
    .object([("entries", .array(map { .object([("key", $0.key.fixtureJSON), ("value", $0.value.fixtureJSON)]) }))])
  }
}
extension ModelOrderedMap: FixtureValue where Key: FixtureValue, Value: FixtureValue {
  init(fixture: FixtureJSON) throws {
    self.init(try fixture.field("entries").elements.map { (try $0.value("key", Key.self), try $0.value("value", Value.self)) })
  }
  var fixtureJSON: FixtureJSON {
    .object([("entries", .array(map { .object([("key", $0.key.fixtureJSON), ("value", $0.value.fixtureJSON)]) }))])
  }
}
extension Range: FixtureValue where Bound == Int {
  init(fixture: FixtureJSON) throws {
    let first: Int = try fixture.value("first")
    let last: Int = try fixture.value("last")
    guard last < Int.max, first <= last + 1 else { throw FixtureFailure("Invalid IntRange: \(fixture)") }
    self = first..<(last + 1)
  }
  var fixtureJSON: FixtureJSON { .object([("first", lowerBound.fixtureJSON), ("last", (upperBound - 1).fixtureJSON)]) }
}

func fixtureURL(_ name: String) -> URL? {
  Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")
}
func fixtureExists(_ name: String) -> Bool { fixtureURL(name) != nil }
typealias FixtureHandler = (FixtureJSON) throws -> FixtureJSON

func fixtureHandler(_ function: String, in handlers: [String: FixtureHandler]) throws -> FixtureHandler {
  guard let key = handlers.keys.first(where: { textEquals($0, function) }), let handler = handlers[key] else {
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
    do { handler = try fixtureHandler(function, in: handlers) }
    catch {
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
        let input = try testCase.field("input")
        guard try includeCase(input) else { continue }
        let expected = try testCase.field("output")
        let actual: FixtureJSON
        do { actual = try handler(input) }
        catch SeriesContainerError.emptyIssues { actual = .object([("throws", .string("NoSuchElementException"))]) }
        catch SeriesContainerError.missingSeriesGrouping { actual = .object([("throws", .string("IllegalArgumentException"))]) }
        catch LibrarySearchError.negativeLimit { actual = .object([("throws", .string("IllegalArgumentException"))]) }
        catch ListRulesDecodingError.malformedPercentEscape { actual = .object([("throws", .string("IllegalArgumentException"))]) }
        catch JournalPaceError.notANumber { actual = .object([("throws", .string("IllegalArgumentException"))]) }
        #expect(actual == expected, "\(label)\nKotlin: \(expected)\nSwift:  \(actual)")
      } catch {
        Issue.record("\(label): \(error)")
      }
    }
  }
}

func fixtureZone(_ input: FixtureJSON) throws -> TimeZone {
  let name: String = try input.value("zone")
  guard let zone = TimeZone(identifier: name) else { throw FixtureFailure("Invalid zone: \(name)") }
  return zone
}
func fixtureLocalDate(_ text: String) throws -> Date {
  // Writer uses ISO LocalDate. Its current cases are all post-cutover dates.
  let formatter = DateFormatter()
  formatter.locale = Locale(identifier: "en_US_POSIX")
  formatter.calendar = Calendar(identifier: .iso8601)
  formatter.timeZone = .gmt
  formatter.dateFormat = "yyyy-MM-dd"
  formatter.isLenient = false
  guard let date = formatter.date(from: text), textEquals(formatter.string(from: date), text) else {
    throw FixtureFailure("Invalid/unsupported ISO local date: \(text)")
  }
  return date
}

// JournalItemSummary.continuedDatesEpochMillis has no explicit-zone overload. Run its
// zone-tagged cases in separate processes, never change the parallel test process's timezone.
let fixtureZoneEnvironmentKey = "YABAI_COREMODEL_FIXTURE_CHILD_ZONE"
func runJournalFixtures(handlers: [String: FixtureHandler]) throws {
  let childZone = ProcessInfo.processInfo.environment[fixtureZoneEnvironmentKey]
  try runFixtures("JournalModels", handlers: handlers) { input in
    let zone = try input.fields.first { $0.0 == "zone" }?.1
    return try zone.map { try String(fixture: $0) } == childZone
  }
  if childZone == nil {
    guard let url = fixtureURL("JournalModels") else { throw FixtureFailure("Missing JournalModels.json") }
    let functions = try FixtureJSON.parse(Data(contentsOf: url)).field("functions").fields
    var zones = ModelStringSet()
    for (_, cases) in functions {
      for testCase in try cases.elements {
        let input = try testCase.field("input")
        if let zone = try input.fields.first(where: { $0.0 == "zone" })?.1 {
          zones.insert(try String(fixture: zone))
        }
      }
    }
    for zone in zones { try runFixtureTestProcess(filter: "JournalModelsFixtureTest", zone: zone) }
  } else {
    let expected = try #require(childZone.flatMap(TimeZone.init(identifier:)))
    #expect(TimeZone.current == expected, "Child process must use fixture zone \(expected)")
    print("YABAI_FIXTURE_WORKER_COMPLETED: \(expected.identifier)")
  }
}

func runFixtureTestProcess(filter: String, zone: String) throws {
  // Reuse SwiftPM's test helper and bundle arguments. This supports both SwiftPM's legacy
  // executable and the Xcode-build-system helper used by kit-test.sh on this Mac.
  let process = Process()
  process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
  var arguments: [String] = []
  var index = 1
  while index < CommandLine.arguments.count {
    let arg = CommandLine.arguments[index]
    if arg == "--filter" || arg == "--skip" { index += 2; continue }
    arguments.append(arg)
    index += 1
  }
  process.arguments = arguments + ["--filter", filter]
  var environment = ProcessInfo.processInfo.environment
  environment[fixtureZoneEnvironmentKey] = zone
  environment["TZ"] = zone
  process.environment = environment
  let pipe = Pipe()
  process.standardOutput = pipe
  process.standardError = pipe
  try process.run()
  // Drain while running: a long mismatch log must not fill the pipe and deadlock waitUntilExit.
  let output = pipe.fileHandleForReading.readDataToEndOfFile()
  process.waitUntilExit()
  let log = String(decoding: output, as: UTF8.self)
  guard process.terminationReason == .exit, process.terminationStatus == 0,
    log.contains("YABAI_FIXTURE_WORKER_COMPLETED:")
  else {
    throw FixtureFailure("\(filter) in \(zone) failed (\(process.terminationStatus)):\n"
      + log)
  }
}
