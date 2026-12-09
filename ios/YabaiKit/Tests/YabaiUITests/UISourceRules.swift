import Foundation

/// Kept in tests: no production dependency on filesystem inspection.
enum UISourceRules {
    enum Rule: String, CaseIterable { case layout, design, components }
    static let sourceRoot = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources")
    // These targets own no views. A future target is scanned unless explicitly declared logic-only here.
    static let excluded: Set<String> = ["YabaiUI", "CoreModel", "CoreCommon", "CoreNetwork", "CoreDatabase", "DataKavita", "DataGrimmory", "DataStump", "DataRepository", "DataLocal", "AppCore", "AppKavita", "AppGrimmory", "AppStump"]
    static func violations(_ rule: Rule, root: URL = sourceRoot) throws -> [String] {
        let app = root.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Yabai")
        var result = try scan(rule, root: root, isApp: false)
        if FileManager.default.fileExists(atPath: app.path) {
            result += try scan(rule, root: app, isApp: true)
        }
        return result.sorted()
    }
    private static func scan(_ rule: Rule, root: URL, isApp: Bool) throws -> [String] {
        guard let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) else { throw CocoaError(.fileReadNoSuchFile) }
        var result: [String] = []
        for case let file as URL in walker {
            let relative = (isApp ? "Yabai/" : "") + String(file.path.dropFirst(root.path.count + 1))
            if !isApp && excluded.contains(relative.split(separator: "/").first.map(String.init) ?? "") { walker.skipDescendants(); continue }
            guard file.pathExtension == "swift" else { continue }
            let source = try String(contentsOf: file, encoding: .utf8)
            result += inspect(rule, source: source, path: relative).map { "\(relative): \($0)" }
        }
        return result.sorted()
    }
    static func matches(_ pattern: String, _ source: String) -> [NSTextCheckingResult] {
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
        return expression.matches(in: source, range: NSRange(source.startIndex..., in: source))
    }
    static func inspect(_ rule: Rule, source: String, path: String) -> [String] {
        // Comments and string contents cannot create a padding/control violation. Quotes are
        // retained so Image(systemName:) is still detectable, including multiline calls.
        let code = masked(source)
        var result: [String] = []
        switch rule {
        case .layout:
            if !matches(#"\b(contentTopInset|contentInset|contentTop)\s*\+\s*\d|\d+(?:\.\d+)?\s*\+\s*(?:AppLayout\.)?(contentTopInset|contentInset|contentTop)\b"#, code).isEmpty { result.append("Own content-top offset") }
        case .design:
            let titles = ["FeatureLibrary/LibraryHeader.swift", "FeatureLists/UserListPage.swift", "FeatureSettings/SourceStartFlow.swift"]
            if !titles.contains(path) && !matches(#"\bAppScreenTitle\s*\("#, code).isEmpty { result.append("Screen-name title outside content-title owners") }
            if literalCount(in: code, calls: #"\b(?:padding|contentMargins|safeAreaPadding|EdgeInsets)\s*\("#) > 0 { result.append("Literal padding") }
            if literalCount(in: code, calls: #"\b(?:cornerRadius|RoundedRectangle|UnevenRoundedRectangle)\s*\("#) > 0 { result.append("Literal radius") }
            if !matches(#"\bspacing\s*:\s*-?\d"#, code).isEmpty { result.append("Literal spacing") }
            if !matches(#"\.font\s*\(\s*\.system\b|\bFont\.system\b"#, code).isEmpty { result.append("System font outside kit") }
            if !matches(#"\bColor\s*\(|\bColor\.(?:red|blue|green|black|white|gray|yellow|orange|purple|pink|cyan|mint|brown|clear)\b|\.(?:foregroundStyle|foregroundColor|background|tint)\s*\(\s*\.(?:red|blue|green|black|white|gray|yellow|orange|purple|pink|cyan|mint|brown|clear)\b"#, code).isEmpty { result.append("Literal color") }
        case .components:
            let primitives = "Button|Toggle|Slider|TextField|SecureField|TextEditor|ProgressView|Divider|Menu|GroupBox|Picker"
            if !matches("\\b(?:\(primitives))\\s*(?:\\([^)]*\\))?\\s*\\{", code).isEmpty || !matches("\\b(?:\(primitives))\\s*\\(", code).isEmpty { result.append("Raw SwiftUI control") }
            if !matches(#"\bImage\s*\(\s*(?:decorative:\s*)?systemName\s*:|\bLabel\s*\([^)]*\bsystemImage\s*:"#, code).isEmpty { result.append("SF Symbols outside kit") }
            if !matches(#"\.(?:alert|confirmationDialog|sheet|popover)\s*\("#, code).isEmpty { result.append("Raw presentation outside kit") }
        }
        return result
    }
    static func literalCount(in source: String, calls: String) -> Int {
        let ns = source as NSString
        return matches(calls, source).reduce(0) { count, match in
            let start = match.range.location + match.range.length - 1
            var end = start, depth = 0
            while end < ns.length {
                let c = ns.character(at: end)
                if c == 40 { depth += 1 }
                if c == 41 { depth -= 1; if depth == 0 { break } }
                end += 1
            }
            let arguments = ns.substring(with: NSRange(location: start, length: min(end + 1, ns.length) - start))
            return count + matches(#"(?<![\w.])-?\d+(?:\.\d+)?\b"#, arguments).count
        }
    }
    /// A small lexer for comments and strings, preserving newlines/offsets and nested block comments.
    static func masked(_ source: String) -> String {
        let chars = Array(source); var result = "", i = 0, depth = 0; var inString = false
        while i < chars.count {
            let c = chars[i], next: Character? = i + 1 < chars.count ? chars[i+1] : nil
            if depth > 0 {
                if c == "/", next == "*" { depth += 1; result += "  "; i += 2; continue }
                if c == "*", next == "/" { depth -= 1; result += "  "; i += 2; continue }
                result.append(c == "\n" ? c : " "); i += 1; continue
            }
            if inString {
                if c == "\\", next != nil { result += "  "; i += 2; continue }
                if c == "\"" { inString = false; result.append(c) } else { result.append(c == "\n" ? c : " ") }
                i += 1; continue
            }
            if c == "/", next == "/" {
                while i < chars.count && chars[i] != "\n" { result.append(" "); i += 1 }; continue
            }
            if c == "/", next == "*" { depth = 1; result += "  "; i += 2; continue }
            if c == "\"" { inString = true }
            result.append(c); i += 1
        }
        return result
    }
}
