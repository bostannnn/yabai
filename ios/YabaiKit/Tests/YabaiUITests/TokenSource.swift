import Foundation

let regenerationHint = "Token source differs: run python3 -I ios/scripts/gen-tokens.py"

struct TokenSource: Decodable {
    struct Theme: Decodable {
        let id: String
        let name: String
        let kind: String
    }

    enum ThemeValue: Decodable {
        case global(String)
        case themes([String: String])

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let string = try? container.decode(String.self) {
                self = .global(string)
            } else {
                self = .themes(try container.decode([String: String].self))
            }
        }

        func value(for theme: String) throws -> String {
            switch self {
            case let .global(value): value
            case let .themes(values):
                if let value = values[theme] { value }
                else { throw SourceError("Missing theme \(theme)") }
            }
        }
    }

    struct ColorToken: Decodable {
        let name: String
        let value: ThemeValue
    }

    struct Colors: Decodable {
        let themes: [Theme]
        let tokens: [ColorToken]
    }

    struct Dimension: Decodable {
        let name: String
        let value: String
    }

    struct Dimensions: Decodable {
        let tokens: [Dimension]
    }

    struct Style: Decodable {
        let name: String
        let fontSize: String
        let lineHeight: String
        let fontWeight: Int
        let letterSpacing: String?
    }

    struct Group: Decodable {
        let name: String
        let family: String
        let styles: [Style]
    }

    struct Face: Decodable {
        let family: String
        let file: String
        let weight: String
        let style: String
    }

    struct Typography: Decodable {
        let fonts: [Face]
        let families: [String: String]
        let groups: [Group]
    }

    let color: Colors
    let spacing: Dimensions
    let radius: Dimensions
    let type: Typography

    static func data() throws -> Data {
        // Test directory -> Tests -> YabaiKit -> ios -> repository root.
        let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../../docs/design/system/project/tokens.json")
            .standardizedFileURL
        do {
            return try Data(contentsOf: source)
        } catch {
            throw SourceError("Cannot read \(source.path): \(error)")
        }
    }

    static func read() throws -> Self {
        do { return try JSONDecoder().decode(Self.self, from: data()) }
        catch { throw SourceError("Cannot decode token source: \(error)") }
    }
}

struct SourceError: Error, CustomStringConvertible {
    let description: String
    init(_ detail: String) { description = "\(detail). \(regenerationHint)" }
}

func captures(_ pattern: String, in text: String) throws -> [String]? {
    let regex = try NSRegularExpression(pattern: pattern)
    let range = NSRange(text.startIndex..., in: text)
    guard let match = regex.firstMatch(in: text, range: range), match.range == range else { return nil }
    return (1..<match.numberOfRanges).map { index in
        guard let range = Range(match.range(at: index), in: text) else { return "" }
        return String(text[range])
    }
}

func scalar(_ text: String, suffix: String) throws -> CGFloat {
    guard text.hasSuffix(suffix), let value = Double(text.dropLast(suffix.count)), value.isFinite else {
        throw SourceError("Unknown \(suffix) value \(text)")
    }
    return CGFloat(value)
}
