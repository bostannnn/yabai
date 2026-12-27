import Foundation

/// Kept in tests: no production dependency on filesystem inspection.
enum UISourceRules {
    enum Rule: String, CaseIterable { case layout, design, components, weights }
    static let sourceRoot = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources")
    // These targets own no views. A future target is scanned unless explicitly declared logic-only here.
    static let excluded: Set<String> = ["YabaiUI", "CoreModel", "CoreCommon", "CoreNetwork", "CoreDatabase", "DataKavita", "DataGrimmory", "DataRepository", "DataLocal", "AppCore", "AppKavita", "AppGrimmory"]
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
            let target = relative.split(separator: "/").first.map(String.init) ?? ""
            if !isApp && excluded.contains(target) && !(rule == .weights && target == "YabaiUI") { walker.skipDescendants(); continue }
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
        case .weights:
            return weightViolations(code, path: path)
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
            // A page declared by a flag can redraw without end; see AGENTS.md. A tab's pages are one path (`PhonePage`).
            if !matches(#"\.navigationDestination\s*\(\s*(?:isPresented|item)\s*:"#, code).isEmpty { result.append("Page outside the stack's path") }
            // SwiftUI drops the last of several quick changes; see `AppLatest`.
            if !matches(#"\.task\s*\(\s*id\s*:"#, code).isEmpty { result.append("Task that can miss the last value") }
        }
        return result
    }
    private static func weightViolations(_ code: String, path: String) -> [String] {
        // Only book faces, jacket artwork and the EPUB font declarations/preview are exempt.
        let exceptions = [
            "YabaiUI/AppBookType.swift": "regular ? 400 : 500",
            "YabaiUI/LoopReaderContents.swift": "book: true",
            "FeatureLibrary/LibraryCoverPlaceholder+Views.swift": "",
            "FeatureReaderEPUB/EpubNavigatorConfiguration.swift": "...",
            "FeatureReaderEPUB/EpubNavigatorConfiguration+Readium.swift": "weight: face.weight.lowerBound",
            "FeatureReaderEPUB/EpubReaderPreferencesControls+Views.swift": "case .Sans:"
        ]
        let weight = #"(?:\b[4-7]00\b|\.(?:regular|medium|semibold|bold)\b)"#
        // Inspect only the weight argument. Sizes and line heights may be expressions,
        // and a conditional can call a function with arguments of its own.
        let pattern = #"\bweight\s*:(?!\s*(?:UI|NS)?Font\.Weight\s*=)|\.(?:fontWeight|weight|bold)\s*\(|\b(?:(?:LoopControlType|LoopReaderType)\s*\.\s*)?style\s*\("#
        let ns = code as NSString
        return matches(pattern, code).compactMap { match in
            let prefix = ns.substring(with: match.range)
            let line = ns.substring(with: ns.lineRange(for: match.range))
            if line.contains(".impact(weight:") { return nil } // haptic feedback
            if let exception = exceptions[path], exception.isEmpty || line.contains(exception) { return nil }
            let indices: [Int]
            if prefix.hasPrefix("LoopControlType") { indices = [1] }
            else if prefix.hasPrefix("LoopReaderType") { indices = [2] }
            else if prefix.hasPrefix("style") { indices = [1, 2] }
            else { indices = [0] }
            let legacy = indices.contains { index in
                let value = argument(in: ns, start: NSMaxRange(match.range), index: index)
                return !matches(weight, value).isEmpty
            }
            guard prefix.hasPrefix(".bold") || legacy else { return nil }
            return "Use AppWeight for app text: " + line.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    private static func argument(in code: NSString, start: Int, index: Int) -> String {
        var depth = 0, current = 0, begin = start
        for offset in start..<code.length {
            let c = code.character(at: offset)
            if depth == 0 && (c == 44 || c == 41) { // comma or closing parenthesis
                if current == index { return code.substring(with: NSRange(location: begin, length: offset - begin)) }
                if c == 41 { return "" }
                current += 1
                begin = offset + 1
            } else if c == 40 || c == 91 { depth += 1 }
            else if c == 41 || c == 93 { depth -= 1 }
        }
        return ""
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
