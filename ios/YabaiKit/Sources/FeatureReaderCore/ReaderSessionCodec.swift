import CoreModel
import Foundation

extension String {
  public func enumValueOrNull<T: RawRepresentable>() -> T? where T.RawValue == String {
    // RawRepresentable's String lookup may normalize; reject a non-literal raw value afterwards.
    guard let value = T(rawValue: self), textEquals(value.rawValue, self) else { return nil }
    return value
  }
  public func enumValueOrDefault<T: RawRepresentable>(defaultValue: T) -> T
  where T.RawValue == String {
    enumValueOrNull() ?? defaultValue
  }
  public func toReaderPreferencesMap() -> ModelStringMap<String> {
    do {
      var parser = OrderedPreferencesJSON(self)
      let value = try parser.parse()
      guard case .object(let pairs) = value else { return [:] }
      return ModelStringMap(pairs.map { ($0.key, $0.value.optString) })
    } catch { return [:] }
  }
}
extension ModelStringMap where Value == String {
  public func toReaderPreferencesJson() -> String {
    "{" + map { jsonString($0.key) + ":" + jsonString($0.value) }.joined(separator: ",") + "}"
  }
}
private func jsonString(_ text: String) -> String {
  // Encoding a String cannot fail for JSON; the fallback remains a valid JSON string.
  guard let data = try? JSONEncoder().encode(text), let result = String(data: data, encoding: .utf8)
  else { return "\"\"" }
  return result
}
private indirect enum PreferencesJSON: Hashable, Sendable {
  case string(String)
  case scalar(String)
  case number(Double)
  case array([PreferencesJSON])
  case object(ModelStringMap<PreferencesJSON>)
  var optString: String {
    switch self {
    case .string(let value): return value
    case .number(let value): return readerJSONDoubleText(value)
    default: return json ?? ""
    }
  }
  var json: String? {
    switch self {
    case .string(let text): return jsonString(text)
    case .scalar(let text): return text
    case .number(let number):
      guard number.isFinite else { return nil }
      if number == 0 && number.sign == .minus { return "-0" }
      if let integer = Int64(exactly: number) { return String(integer) }
      return readerJSONDoubleText(number)
    case .array(let values):
      let encoded = values.compactMap(\.json)
      return encoded.count == values.count ? "[" + encoded.joined(separator: ",") + "]" : nil
    case .object(let values):
      var entries: [String] = []
      for (key, value) in values {
        guard let json = value.json else { return nil }
        entries.append(jsonString(key) + ":" + json)
      }
      return "{" + entries.joined(separator: ",") + "}"
    }
  }
}
/// Java's ordinary Double string form uses a decimal point and scientific notation outside [1e-3, 1e7).
private func readerJSONDoubleText(_ value: Double) -> String {
  if value.isNaN { return "NaN" }
  if value.isInfinite { return value < 0 ? "-Infinity" : "Infinity" }
  let text = String(value)
  if value == 0 { return text }
  let magnitude = abs(value)
  if magnitude >= 0.001 && magnitude < 10_000_000 { return text }
  let pieces = text.lowercased().split(separator: "e")
  if pieces.count == 2, let exponent = Int(pieces[1]) {
    let mantissa = String(pieces[0])
    return mantissa + (mantissa.contains(".") ? "" : ".0") + "E" + String(exponent)
  }
  let sign = value < 0 ? "-" : ""
  let unsigned = String(text.drop(while: { $0 == "-" }))
  let halves = unsigned.split(separator: ".", omittingEmptySubsequences: false)
  let whole = halves.first.map(String.init) ?? "0"
  let fraction = halves.dropFirst().first.map(String.init) ?? ""
  let digits = whole + fraction
  guard let first = digits.firstIndex(where: { $0 != "0" }) else { return text }
  let leading = digits.distance(from: digits.startIndex, to: first)
  let exponent = whole.count - leading - 1
  var significant = String(digits[first...])
  while significant.count > 1 && significant.last == "0" { significant.removeLast() }
  let head = significant.removeFirst()
  return sign + String(head) + "." + (significant.isEmpty ? "0" : significant) + "E"
    + String(exponent)
}
/// Ordered UTF-16 parser, following Android JSONTokener's syntax, including its legacy leniency.
/// Reference: https://android.googlesource.com/platform/libcore/+/refs/heads/main/json/src/main/java/org/json/JSONTokener.java
private struct OrderedPreferencesJSON {
  var units: [UInt16]
  var index = 0
  init(_ text: String) {
    units = Array(text.utf16)
    if units.first == 0xFEFF { index = 1 }
  }
  enum ParseError: Error { case invalid }
  mutating func clean() throws -> UInt16? {
    while index < units.count {
      let unit = units[index]
      index += 1
      if [9, 10, 13, 32].contains(unit) { continue }
      if unit == 35 || (unit == 47 && index < units.count && units[index] == 47) {
        while index < units.count && units[index] != 10 && units[index] != 13 { index += 1 }
        continue
      }
      if unit == 47 && index < units.count && units[index] == 42 {
        index += 1
        while index + 1 < units.count && !(units[index] == 42 && units[index + 1] == 47) {
          index += 1
        }
        guard index + 1 < units.count else { throw ParseError.invalid }
        index += 2
        continue
      }
      return unit
    }
    return nil
  }
  mutating func string(quote: UInt16) throws -> String {
    var result: [UInt16] = []
    while index < units.count {
      var unit = units[index]
      index += 1
      if unit == quote { return String(decoding: result, as: UTF16.self) }
      if unit == 92 {
        guard index < units.count else { throw ParseError.invalid }
        unit = units[index]
        index += 1
        switch unit {
        case 117:
          guard index + 4 <= units.count,
            let hex = UInt16(String(decoding: units[index..<index + 4], as: UTF16.self), radix: 16)
          else { throw ParseError.invalid }
          unit = hex
          index += 4
        case 116: unit = 9
        case 98: unit = 8
        case 110: unit = 10
        case 114: unit = 13
        case 102: unit = 12
        default: break
        }
      }
      result.append(unit)
    }
    throw ParseError.invalid
  }
  mutating func parse(depth: Int = 0) throws -> PreferencesJSON {
    guard depth < 512, let unit = try clean() else { throw ParseError.invalid }
    switch unit {
    case 34, 39: return .string(try string(quote: unit))
    case 123:
      var pairs = ModelStringMap<PreferencesJSON>()
      if try clean() == 125 { return .object(pairs) }
      index = max(index - 1, 0)
      while true {
        guard case .string(let key) = try parse(depth: depth + 1),
          let separator = try clean(), separator == 58 || separator == 61
        else { throw ParseError.invalid }
        if index < units.count && units[index] == 62 { index += 1 }
        let value = try parse(depth: depth + 1)
        // JSONObject.put rejects nonfinite numbers (JSONArray.put does not).
        if case .number(let number) = value, !number.isFinite { throw ParseError.invalid }
        pairs[key] = value
        let next = try clean()
        if next == 125 { return .object(pairs) }
        guard next == 44 || next == 59 else { throw ParseError.invalid }
      }
    case 91:
      var values: [PreferencesJSON] = []
      var trailing = false
      while true {
        guard let next = try clean() else { throw ParseError.invalid }
        if next == 93 {
          if trailing { values.append(.scalar("null")) }
          return .array(values)
        }
        if next == 44 || next == 59 {
          values.append(.scalar("null"))
          trailing = true
          continue
        }
        index -= 1
        values.append(try parse(depth: depth + 1))
        let separator = try clean()
        if separator == 93 { return .array(values) }
        guard separator == 44 || separator == 59 else { throw ParseError.invalid }
        trailing = true
      }
    default:
      index -= 1
      let start = index
      let delimiters: [UInt16] = [123, 125, 91, 93, 47, 92, 58, 44, 61, 59, 35, 32, 9, 12, 10, 13]
      while index < units.count && !delimiters.contains(units[index]) { index += 1 }
      guard index > start else { throw ParseError.invalid }
      let token = String(decoding: units[start..<index], as: UTF16.self)
      switch rootLower(token) {
      case "true": return .scalar("true")
      case "false": return .scalar("false")
      case "null": return .scalar("null")
      default: break
      }
      if !token.contains(".") {
        let hex = literalPrefix(token, "0x") || literalPrefix(token, "0X")
        let octal = !hex && literalPrefix(token, "0") && token.utf16.count > 1
        let number = String(token.dropFirst(hex ? 2 : octal ? 1 : 0))
        if let integer = Int64(number, radix: hex ? 16 : octal ? 8 : 10) {
          return .scalar(String(integer))
        }
      }
      let numeric =
        token.last.map { "fFdD".contains($0) } == true ? String(token.dropLast()) : token
      if let number = Double(numeric) { return .number(number) }
      return .string(token)
    }
  }
}
