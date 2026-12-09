import CoreModel
import Foundation

/// The Readium boundary contains values only. Service answers are supplied by the adapter,
/// never inferred from a manifest by the reader logic.
struct EpubPublicationModel: Hashable, Sendable {
    var readingOrder: [EpubLink] = []
    var tableOfContents: [EpubLink] = []
    var positionsByReadingOrder: [[EpubLocator]] = []
    var metadata = EpubMetadata()
    var linkLocators: [EpubLinkLocation] = []
    var progressionLocators: [EpubProgressionLocation] = []

    func locatorFromLink(_ link: EpubLink) -> EpubLocator? {
        linkLocators.first { $0.link == link }?.locator
    }
    func locateProgression(_ progression: Double) -> EpubLocator? {
        progressionLocators.first { $0.progression == progression }?.locator
    }
}
struct EpubLinkLocation: Hashable, Sendable {
    var link: EpubLink
    var locator: EpubLocator?
}
struct EpubProgressionLocation: Hashable, Sendable {
    var progression: Double
    var locator: EpubLocator?
}
struct EpubMetadata: Hashable, Sendable {
    var readingProgression: EpubReadingProgression = .LTR
    var layout: EpubLayout? = nil
    var languages: [String] = []
    static func == (a: Self, b: Self) -> Bool {
        a.readingProgression == b.readingProgression && a.layout == b.layout && a.languages.map(textKey) == b.languages.map(textKey)
    }
    func hash(into h: inout Hasher) { h.combine(readingProgression); h.combine(layout); h.combine(languages.map(textKey)) }
}
enum EpubReadingProgression: String, Codable, Sendable { case LTR = "ltr", RTL = "rtl", TTB = "ttb", BTT = "btt", AUTO = "auto" }
enum EpubLayout: String, Codable, Sendable { case FIXED = "fixed", REFLOWABLE = "reflowable" }
struct EpubLink: Hashable, Sendable {
    var href: String
    var mediaType: String? = nil
    var title: String? = nil
    var children: [EpubLink] = []
    static func == (a: Self, b: Self) -> Bool {
        textEquals(a.href, b.href) && a.mediaType.map(textKey) == b.mediaType.map(textKey)
            && a.title.map(textKey) == b.title.map(textKey) && a.children == b.children
    }
    func hash(into h: inout Hasher) {
        h.combine(textKey(href)); h.combine(mediaType.map(textKey)); h.combine(title.map(textKey)); h.combine(children)
    }
}

/// An extension value in locations, including nested unknown keys, survives a saved-session round trip.
indirect enum EpubJSONValue: Hashable, Sendable, Codable {
    case null, bool(Bool), number(Double), integer(Int64), string(String), array([Self]), object(ModelStringMap<Self>)
    init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let value = try? c.decode(Bool.self) { self = .bool(value) }
        else if let value = try? c.decode(Int64.self) { self = .integer(value) }
        else if let value = try? c.decode(Double.self) { self = .number(value) }
        else if let value = try? c.decode(String.self) { self = .string(value) }
        else if let value = try? c.decode([Self].self) { self = .array(value) }
        else {
            let object = try decoder.container(keyedBy: EpubJSONKey.self)
            self = .object(ModelStringMap(try object.allKeys.map { ($0.stringValue, try object.decode(Self.self, forKey: $0)) }))
        }
    }
    func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let v): try c.encode(v)
        case .number(let v): try c.encode(v)
        case .integer(let v): try c.encode(v)
        case .string(let v): try c.encode(v)
        case .array(let v): try c.encode(v)
        case .object(let v):
            var object = encoder.container(keyedBy: EpubJSONKey.self)
            for (key, value) in v { try object.encode(value, forKey: EpubJSONKey(key)) }
        }
    }
    var string: String? { if case .string(let v) = self { v } else { nil } }
    var number: Double? {
        switch self { case .number(let v): v; case .integer(let v): Double(v); case .string(let v): Double(v); default: nil }
    }
    var object: ModelStringMap<Self>? { if case .object(let v) = self { v } else { nil } }
    /// JSONObject's insertion order, slash escaping and integral number spelling.
    func jsonString() throws -> String {
        switch self {
        case .null: return "null"
        case .bool(let v): return v ? "true" : "false"
        case .integer(let v): return String(v)
        case .number(let v):
            guard v.isFinite else { throw EpubModelError.invalidJSON }
            if v == 0 { return v.sign == .minus ? "-0" : "0" }
            let text = String(v)
            return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
        case .string(let v):
            let data = try JSONEncoder().encode(v)
            return String(decoding: data, as: UTF8.self)
        case .array(let v): return "[" + (try v.map { try $0.jsonString() }).joined(separator: ",") + "]"
        case .object(let v): return "{" + (try v.map { try Self.string($0.key).jsonString() + ":" + $0.value.jsonString() }).joined(separator: ",") + "}"
        }
    }
    static func == (a: Self, b: Self) -> Bool {
        switch (a, b) {
        case (.null, .null): true
        case (.bool(let a), .bool(let b)): a == b
        case (.number(let a), .number(let b)): a.bitPattern == b.bitPattern || (a.isNaN && b.isNaN)
        case (.integer(let a), .integer(let b)): a == b
        case (.integer(let a), .number(let b)), (.number(let b), .integer(let a)):
            Int64(exactly: b) == a && !(a == 0 && b.sign == .minus)
        case (.string(let a), .string(let b)): textEquals(a, b)
        case (.array(let a), .array(let b)): a == b
        case (.object(let a), .object(let b)): a == b
        default: false
        }
    }
    func hash(into h: inout Hasher) {
        switch self {
        case .null: h.combine(0)
        case .bool(let v): h.combine(1); h.combine(v)
        case .number(let v): h.combine(2); h.combine(v.isNaN ? Double.nan.bitPattern : v.bitPattern)
        case .integer(let v): h.combine(2); h.combine(Double(v).bitPattern)
        case .string(let v): h.combine(3); h.combine(textKey(v))
        case .array(let v): h.combine(4); h.combine(v)
        case .object(let v): h.combine(5); h.combine(v)
        }
    }
}
private struct EpubJSONKey: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }
    init(_ value: String) { stringValue = value }
    init?(stringValue: String) { self.init(stringValue) }
    init?(intValue: Int) { return nil }
}
enum EpubModelError: Error { case invalidJSON, notANumber, emptySteps }

struct EpubLocator: Hashable, Sendable, Codable, ModelCopying {
    var href: String
    var mediaType: String
    var title: String? = nil
    var locations = Locations()
    var text = Text()

    struct Locations: Hashable, Sendable, ModelCopying {
        var fragments: [String] = []
        var progression: Double? = nil
        var position: Int? = nil
        var totalProgression: Double? = nil
        var otherLocations: ModelStringMap<EpubJSONValue> = [:]
        static func == (a: Self, b: Self) -> Bool { a.json == b.json }
        func hash(into h: inout Hasher) { h.combine(json) }
        var json: EpubJSONValue {
            var values: ModelStringMap<EpubJSONValue> = [:]
            if !fragments.isEmpty { values["fragments"] = .array(fragments.map(EpubJSONValue.string)) }
            if let progression { values["progression"] = .number(progression) }
            if let position { values["position"] = .number(Double(position)) }
            if let totalProgression { values["totalProgression"] = .number(totalProgression) }
            for (key, value) in otherLocations { values[key] = value }
            return .object(values)
        }
    }
    struct Text: Hashable, Sendable {
        var before: String? = nil
        var highlight: String? = nil
        var after: String? = nil
        static func == (a: Self, b: Self) -> Bool { a.json == b.json }
        func hash(into h: inout Hasher) { h.combine(json) }
        var json: EpubJSONValue {
            var values: ModelStringMap<EpubJSONValue> = [:]
            if let before { values["before"] = .string(before) }
            if let highlight { values["highlight"] = .string(highlight) }
            if let after { values["after"] = .string(after) }
            return .object(values)
        }
    }
    init(href: String, mediaType: String, title: String? = nil, locations: Locations = .init(), text: Text = .init()) {
        self.href = href; self.mediaType = mediaType; self.title = title; self.locations = locations; self.text = text
    }
    init(from decoder: any Decoder) throws {
        let value = try EpubJSONValue(from: decoder)
        guard let object = value.object, let href = object["href"]?.string, let type = object["type"]?.string,
            !href.isEmpty, !type.isEmpty else { throw EpubModelError.invalidJSON }
        self.init(href: href, mediaType: type, title: object["title"]?.string)
        if var loc = object["locations"]?.object {
            if case .array(let fragments) = loc["fragments"] { locations.fragments = fragments.compactMap(\.string) }
            locations.progression = loc["progression"]?.number.flatMap { (0...1).contains($0) ? $0 : nil }
            locations.position = loc["position"]?.number.map(kotlinInt).flatMap { $0 > 0 ? $0 : nil }
            locations.totalProgression = loc["totalProgression"]?.number.flatMap { (0...1).contains($0) ? $0 : nil }
            for key in ["fragments", "progression", "position", "totalProgression"] { loc[key] = nil }
            locations.otherLocations = loc
        }
        if let text = object["text"]?.object {
            self.text = Text(before: text["before"]?.string, highlight: text["highlight"]?.string, after: text["after"]?.string)
        }
    }
    func encode(to encoder: any Encoder) throws { try json.encode(to: encoder) }
    var json: EpubJSONValue {
        var values: ModelStringMap<EpubJSONValue> = ["href": .string(href), "type": .string(mediaType)]
        if let title { values["title"] = .string(title) }
        if locations.json.object?.isEmpty == false { values["locations"] = locations.json }
        if text.json.object?.isEmpty == false { values["text"] = text.json }
        return .object(values)
    }
    func jsonString() throws -> String { try json.jsonString() }
    static func fromJSON(_ json: String) -> Self? { try? JSONDecoder().decode(Self.self, from: Data(json.utf8)) }
    static func == (a: Self, b: Self) -> Bool { a.json == b.json }
    func hash(into h: inout Hasher) { h.combine(json) }
}

/// URI operations do not re-encode or canonicalize the path. Only fragment/path access decodes escapes.
func epubRemoveFragment(_ href: String) -> String {
    String(href.prefix { $0 != "#" })
}
func epubFragment(_ href: String) -> String? {
    guard let index = href.firstIndex(of: "#") else { return nil }
    let encoded = String(href[href.index(after: index)...])
    return encoded.removingPercentEncoding ?? encoded
}
func epubResourcePath(_ href: String) -> String? {
    var path = String(epubRemoveFragment(href).prefix { $0 != "?" })
    if let scheme = path.range(of: "://", options: .literal) {
        let authority = path[scheme.upperBound...]
        path = authority.firstIndex(of: "/").map { String(path[$0...]) } ?? ""
    }
    path = path.removingPercentEncoding ?? path
    if literalPrefix(path, "./") { path = String(path.dropFirst(2)) }
    path = String(path.drop { $0 == "/" })
    return path.isEmpty ? nil : path
}

/// The exact preference decisions, expressed without importing the navigator.
struct EpubNavigatorPreferencesModel: Hashable, Sendable {
    var fontFamily: String?
    var fontSize: Double?
    var lineHeight: Double?
    var pageMargins: Double?
    var paragraphSpacing: Double?
    var paragraphIndent: Double?
    var textAlign: String?
    var scroll: Bool
    var columnCount: String
    var publisherStyles: Bool
    var spread: String
    var theme: String
    var backgroundColor: Int
    var textColor: Int
}
