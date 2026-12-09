import CoreModel
import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

private let EpubNoteTextMarkerPattern = #"^[\[(]?([0-9]{1,3}|[*†‡§¶]{1,3})[\])]?(?:[.:]?[ \t\n\x0B\f\r]|(?<=[*†‡§¶])(?=\p{L}))"#
private let EpubNumberedNoteIdPattern = #"_?(fn|ftn|note|footnote|endnote|enote|edn|en|nt|n)[-_.:]?[0-9]+"#
private let EpubNoteTypes: ModelStringSet = ["footnote", "endnote", "rearnote", "note"]
private let EpubNoteRoles: ModelStringSet = ["doc-footnote", "doc-endnote"]
private let EpubNoteClasses: ModelStringSet = ["footnote", "endnote", "rearnote"]
private let EpubNoteBlockTags: ModelStringSet = ["p", "li", "div", "aside", "dd", "dt", "blockquote", "td"]
private let EpubContainerTags: ModelStringSet = ["html", "body", "section", "article", "nav", "main", "header", "footer"]
private let EpubUnmarkedNoteMaxLength = 2_000
private let javaWhitespace = #"[ \t\n\x0B\f\r]+"#

struct EpubFootnoteHeading: Hashable, Sendable {
    var title: String
    var text: String
    static func == (a: Self, b: Self) -> Bool { textEquals(a.title, b.title) && textEquals(a.text, b.text) }
    func hash(into h: inout Hasher) { h.combine(textKey(title)); h.combine(textKey(text)) }
}
func epubFootnoteHeading(_ body: String) -> EpubFootnoteHeading {
    let body = trimmed(body)
    guard let marker = epubMatch(EpubNoteTextMarkerPattern, body),
          let range = Range(marker.range(at: 1), in: body) else { return .init(title: "Note", text: body) }
    let number = String(body[range])
    guard number.utf16.allSatisfy({ (48...57).contains($0) }) else { return .init(title: "Note", text: body) }
    let text = (body as NSString).substring(from: NSMaxRange(marker.range))
    return .init(title: "Note \(number)", text: trimmed(text))
}
func isSameEpubResource(_ target: String, _ current: String) -> Bool {
    textEquals(epubRemoveFragment(target), epubRemoveFragment(current))
}
func extractEpubNoteText(_ html: String, targetId: String) -> String? {
    if trimmed(html).isEmpty { return nil }
    let text = extractNoteTextFromDocument(html, targetId: targetId)
        ?? extractUnmarkedNoteHtml(html, targetId: targetId).map(htmlFootnoteToPlainText)
    guard let text, !trimmed(text).isEmpty, text.utf16.count > 3 else { return nil }
    return text
}
/// Internal so the fallback boundary can be tested independently of its eventual text result.
func extractNoteTextFromDocument(_ html: String, targetId: String) -> String? {
    guard let root = epubParseDocument(html), let target = root.findElementById(targetId) else { return nil }
    let ancestors = target.ancestorsOrSelf()
    if let note = ancestors.first(where: { $0.isMarkedEpubNote }) { return note.normalizedText }
    guard let block = ancestors.prefix(while: { !EpubContainerTags.contains(rootLower($0.tag)) })
        .first(where: { EpubNoteBlockTags.contains(rootLower($0.tag)) }),
        let text = block.normalizedText, text.utf16.count <= EpubUnmarkedNoteMaxLength else { return nil }
    let looksLikeNote = numberedNoteId(targetId) || numberedNoteId(block.attributes["id"] ?? "")
        || epubMatch(EpubNoteTextMarkerPattern, text) != nil
    return looksLikeNote ? text : nil
}
private func extractUnmarkedNoteHtml(_ html: String, targetId: String) -> String? {
    guard numberedNoteId(targetId) else { return nil }
    let escaped = NSRegularExpression.escapedPattern(for: targetId)
    let pattern = #"<([A-Za-z][A-Za-z0-9:_-]*)(?=[^>]*(?:[ \t\n\x0B\f\r]id|xml:id)[ \t\n\x0B\f\r]*=[ \t\n\x0B\f\r]*["']"# + escaped + #"["'])[^>]*>.*?</\1>"#
    guard let match = epubMatch(pattern, html, options: [.caseInsensitive, .dotMatchesLineSeparators]),
          !EpubContainerTags.contains(rootLower((html as NSString).substring(with: match.range(at: 1)))),
          match.range.length <= EpubUnmarkedNoteMaxLength * 2 else { return nil }
    return (html as NSString).substring(with: match.range)
}
private func numberedNoteId(_ text: String) -> Bool {
    guard let match = epubMatch(EpubNumberedNoteIdPattern, text, options: .caseInsensitive) else { return false }
    return match.range == NSRange(location: 0, length: text.utf16.count)
}
private func epubMatch(_ pattern: String, _ text: String, options: NSRegularExpression.Options = []) -> NSTextCheckingResult? {
    (try? NSRegularExpression(pattern: pattern, options: options))?.firstMatch(in: text, range: NSRange(location: 0, length: text.utf16.count))
}
private func epubReplace(_ pattern: String, _ text: String, _ replacement: String, options: NSRegularExpression.Options = []) -> String {
    guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return text }
    return regex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: text.utf16.count), withTemplate: replacement)
}

/// XMLParser supplies qualified names and concatenates descendant character content in source order.
final class EpubNoteElement {
    let tag: String
    let attributes: ModelStringMap<String>
    weak var parent: EpubNoteElement?
    var children: [EpubNoteElement] = []
    var textContent = ""
    init(tag: String, attributes: [String: String], parent: EpubNoteElement?) {
        self.tag = tag; self.attributes = ModelStringMap(attributes.map { ($0.key, $0.value) }); self.parent = parent
    }
    func findElementById(_ id: String) -> EpubNoteElement? {
        if textEquals(attributes["id"] ?? "", id) || textEquals(attributes["xml:id"] ?? "", id) { return self }
        for child in children { if let found = child.findElementById(id) { return found } }
        return nil
    }
    func ancestorsOrSelf() -> [EpubNoteElement] {
        var result = [self]
        var next = parent
        while let node = next, !textEquals(rootLower(node.tag), "html") { result.append(node); next = node.parent }
        return result
    }
    var isMarkedEpubNote: Bool {
        if EpubContainerTags.contains(rootLower(tag)) { return false }
        func tokens(_ key: String) -> [String] {
            epubReplace(javaWhitespace, rootLower(attributes[key] ?? ""), " ").split(separator: " ").map(String.init)
        }
        return tokens("epub:type").contains { EpubNoteTypes.contains($0) }
            || tokens("role").contains { EpubNoteRoles.contains($0) }
            || tokens("class").contains { EpubNoteClasses.contains($0) }
    }
    var normalizedText: String? { nonblank(trimmed(epubReplace(javaWhitespace, textContent, " "))) }
}
private final class EpubDocumentBuilder: NSObject, XMLParserDelegate {
    var root: EpubNoteElement?
    var stack: [EpubNoteElement] = []
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String]) {
        let node = EpubNoteElement(tag: qName ?? elementName, attributes: attributeDict, parent: stack.last)
        if let parent = stack.last { parent.children.append(node) } else { root = node }
        stack.append(node)
    }
    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) { _ = stack.popLast() }
    func parser(_ parser: XMLParser, foundCharacters string: String) { for node in stack { node.textContent += string } }
    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) { self.parser(parser, foundCharacters: String(decoding: CDATABlock, as: UTF8.self)) }
}
func epubParseDocument(_ html: String) -> EpubNoteElement? {
    let xml = epubReplace("<!DOCTYPE[^>]*>", html, "", options: .caseInsensitive)
        .replacingOccurrences(of: "&nbsp;", with: "&#160;", options: .literal)
    let parser = XMLParser(data: Data(xml.utf8))
    parser.shouldProcessNamespaces = true
    parser.shouldReportNamespacePrefixes = true
    parser.shouldResolveExternalEntities = false
    parser.externalEntityResolvingPolicy = .never
    let builder = EpubDocumentBuilder()
    parser.delegate = builder
    guard parser.parse(), parser.parserError == nil else { return nil }
    return builder.root
}

/// The note-sized subset of Android FROM_HTML_MODE_COMPACT. This does no WebKit or attributed-string work.
func htmlFootnoteToPlainText(_ html: String) -> String {
    guard let tags = try? NSRegularExpression(pattern: #"<!--.*?-->|<(?:[^>"']|"[^"]*"|'[^']*')*>"#, options: .dotMatchesLineSeparators) else { return trimmed(html) }
    let source = html as NSString
    let blocks: ModelStringSet = ["p", "div", "li", "blockquote", "h1", "h2", "h3", "h4", "h5", "h6"]
    var output = "", offset = 0
    func appendText(_ text: String) {
        let decoded = epubDecodeHTMLEntities(text)
        for scalar in decoded.unicodeScalars {
            if [9, 10, 11, 12, 13, 32].contains(scalar.value) {
                if !output.isEmpty && output.last != " " && output.last != "\n" { output += " " }
            } else { output.unicodeScalars.append(scalar) }
        }
    }
    func blockBreak() {
        while output.last == " " { output.removeLast() }
        if !output.isEmpty && output.last != "\n" { output += "\n" }
    }
    for match in tags.matches(in: html, range: NSRange(location: 0, length: source.length)) {
        appendText(source.substring(with: NSRange(location: offset, length: match.range.location - offset)))
        let markup = source.substring(with: match.range)
        if let tagMatch = epubMatch(#"^</?([A-Za-z][A-Za-z0-9]*)"#, markup) {
            let tag = rootLower((markup as NSString).substring(with: tagMatch.range(at: 1)))
            if tag == "br" { while output.last == " " { output.removeLast() }; output += "\n" }
            else if blocks.contains(tag) { blockBreak() }
        }
        offset = NSMaxRange(match.range)
    }
    appendText(source.substring(from: offset))
    return trimmed(epubReplace(#"\n{3,}"#, output, "\n\n"))
}
private func epubDecodeHTMLEntities(_ text: String) -> String {
    guard let regex = try? NSRegularExpression(pattern: #"&(#x[0-9a-fA-F]+|#X[0-9a-fA-F]+|#[0-9]+|[A-Za-z][A-Za-z0-9]+);"#) else { return text }
    let source = text as NSString
    var result = "", offset = 0
    for match in regex.matches(in: text, range: NSRange(location: 0, length: source.length)) {
        result += source.substring(with: NSRange(location: offset, length: match.range.location - offset))
        let name = source.substring(with: match.range(at: 1))
        let decoded: String?
        if literalPrefix(name, "#x") || literalPrefix(name, "#X") {
            decoded = UInt32(name.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map(String.init)
        } else if literalPrefix(name, "#") { decoded = UInt32(name.dropFirst()).flatMap(Unicode.Scalar.init).map(String.init) }
        else { decoded = EpubHtmlEntities[name] }
        result += decoded ?? source.substring(with: match.range)
        offset = NSMaxRange(match.range)
    }
    return result + source.substring(from: offset)
}
