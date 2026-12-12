import CoreModel
import FeatureReaderComics
import Foundation

struct ImportedComicMetadata: Hashable, Sendable {
  var series: String? = nil
  var issueTitle: String? = nil
  var volume: String? = nil
  var issueNumber: String? = nil
  var writer: String? = nil
  var summary: String? = nil
}
public struct ImportedEpubMetadata: Hashable, Sendable {
  var title: String? = nil
  var author: String? = nil
  public internal(set) var coverEntryName: String? = nil
  var description: String? = nil
}
@concurrent public func extractEpubMetadata(url: URL) async throws -> ImportedEpubMetadata? {
  guard let bytes = try await readZipEntryBytes(url: url, entryName: "META-INF/container.xml"),
    let container = parseXmlDocument(bytes) else { return nil }
  let path = trimmed(container.firstElementByLocalName("rootfile")?.attribute("full-path") ?? "")
  guard !path.isEmpty, let packageBytes = try await readZipEntryBytes(url: url, entryName: path),
    let package = parseXmlDocument(packageBytes) else { return nil }
  return ImportedEpubMetadata(title: package.firstTextByLocalName("title"),
    author: package.firstTextByLocalName("creator"), coverEntryName: package.resolveEpubCoverEntryPath(path),
    description: package.firstTextByLocalName("description"))
}
public func readZipEntryBytes(url: URL, entryName: String) async throws -> Data? {
  try await ZipComicArchiveCodec().readEntryBytes(archiveURL: url, entryName: entryName)
}
func isComicInfoEntryName(_ entryName: String) -> Bool {
  caseInsensitiveCompare(entryName.components(separatedBy: "/").last ?? "", "ComicInfo.xml") == 0
}
func parseComicInfoMetadata(_ bytes: Data) -> ImportedComicMetadata? {
  guard let document = parseXmlDocument(bytes) else { return nil }
  return ImportedComicMetadata(series: document.firstTextByLocalName("Series"),
    issueTitle: document.firstTextByLocalName("Title"), volume: document.firstTextByLocalName("Volume"),
    issueNumber: document.firstTextByLocalName("Number"), writer: document.firstTextByLocalName("Writer"),
    summary: document.firstTextByLocalName("Summary"))
}

// A per-parse DOM. Adjacent parser text/CDATA callbacks concatenate without losing mixed-content order.
// This object never crosses a suspension point or leaves the parsing operation.
final class LocalXmlElement {
  enum Child { case element(LocalXmlElement), text(String) }
  let localName: String
  let attributes: [String: String]
  var children: [Child] = []
  init(localName: String, attributes: [String: String]) { self.localName = localName; self.attributes = attributes }
  func attribute(_ name: String) -> String {
    attributes.first { textEquals($0.key, name) }?.value ?? ""
  }
  var textContent: String {
    children.map { switch $0 { case .element(let element): element.textContent; case .text(let text): text } }.joined()
  }
  var elements: [LocalXmlElement] { children.compactMap { if case .element(let e) = $0 { e } else { nil } } }
  func elementsByLocalName(_ name: String) -> [LocalXmlElement] {
    (textEquals(localName, name) ? [self] : []) + elements.flatMap { $0.elementsByLocalName(name) }
  }
  func firstElementByLocalName(_ name: String) -> LocalXmlElement? { elementsByLocalName(name).first }
  func firstTextByLocalName(_ name: String) -> String? {
    elementsByLocalName(name).lazy.map { trimmed($0.textContent) }.first { !$0.isEmpty }
  }
  func manifestItemElements() -> [LocalXmlElement] {
    firstElementByLocalName("manifest")?.elements.filter { textEquals($0.localName, "item") } ?? []
  }
  func metaCoverId() -> String? {
    for element in elementsByLocalName("meta") where caseInsensitiveCompare(element.attribute("name"), "cover") == 0 {
      let content = trimmed(element.attribute("content"))
      return content.isEmpty ? nil : content
    }
    return nil
  }
  func resolveEpubCoverEntryPath(_ packagePath: String) -> String? {
    let items = manifestItemElements()
    let item: LocalXmlElement?
    if let id = nonblank(metaCoverId()) {
      item = items.first { textEquals($0.attribute("id"), id) }
    } else {
      item = items.first {
        $0.attribute("properties").components(separatedBy: CharacterSet(charactersIn: " \t\n\u{000B}\u{000C}\r"))
          .contains { textEquals($0, "cover-image") }
      }
    }
    let href = trimmed(item?.attribute("href") ?? "")
    return href.isEmpty ? nil : resolveEpubHref(packagePath, href)
  }
}
private final class LocalXmlBuilder: NSObject, XMLParserDelegate {
  var root: LocalXmlElement?
  var stack: [LocalXmlElement] = []
  func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
    qualifiedName qName: String?, attributes attributeDict: [String: String]) {
    let element = LocalXmlElement(localName: elementName, attributes: attributeDict)
    if let parent = stack.last { parent.children.append(.element(element)) } else { root = element }
    stack.append(element)
  }
  func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
    _ = stack.popLast()
  }
  func parser(_ parser: XMLParser, foundCharacters string: String) { stack.last?.children.append(.text(string)) }
  func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
    stack.last?.children.append(.text(String(decoding: CDATABlock, as: UTF8.self)))
  }
}
func parseXmlDocument(_ bytes: Data) -> LocalXmlElement? {
  let builder = LocalXmlBuilder(), parser = XMLParser(data: bytes)
  parser.shouldProcessNamespaces = true
  parser.shouldResolveExternalEntities = false
  parser.delegate = builder
  return parser.parse() ? builder.root : nil
}
func resolveEpubHref(_ packagePath: String, _ href: String) -> String? {
  let path = percentDecoded(href.components(separatedBy: "#").first ?? "")
  guard !path.isEmpty else { return nil }
  let base = path.utf16.first == 47 ? "" : packagePath.range(of: "/", options: [.literal, .backwards]).map { String(packagePath[..<$0.lowerBound]) } ?? ""
  var segments: [String] = []
  for segment in (base + "/" + path).components(separatedBy: "/") {
    if segment.isEmpty || textEquals(segment, ".") { continue }
    if textEquals(segment, "..") { _ = segments.popLast() } else { segments.append(segment) }
  }
  let result = segments.joined(separator: "/")
  return result.isEmpty ? nil : result
}
func percentDecoded(_ value: String) -> String {
  let units = Array(value.utf16)
  guard units.contains(37) else { return value }
  var bytes = Data(), index = 0
  func digit(_ unit: UInt16) -> Int? {
    // Character.digit also accepts fullwidth Latin hex and decimal Unicode digits.
    if (65...70).contains(unit) { return Int(unit - 65 + 10) }
    if (97...102).contains(unit) { return Int(unit - 97 + 10) }
    if (0xFF21...0xFF26).contains(unit) { return Int(unit - 0xFF21 + 10) }
    if (0xFF41...0xFF46).contains(unit) { return Int(unit - 0xFF41 + 10) }
    guard let scalar = UnicodeScalar(unit), scalar.properties.numericType == .decimal,
      let number = scalar.properties.numericValue else { return nil }
    return Int(number)
  }
  while index < units.count {
    if units[index] == 37, index + 2 < units.count,
      let high = digit(units[index + 1]), let low = digit(units[index + 2]) {
      bytes.append(UInt8(high * 16 + low)); index += 3
    } else {
      let end = units[(index + 1)...].firstIndex(of: 37) ?? units.count
      bytes.append(contentsOf: String(decoding: units[index..<end], as: UTF16.self).utf8)
      index = end
    }
  }
  return String(decoding: bytes, as: UTF8.self)
}

extension ImportedComicMetadata {
  private var identity: [[UInt16]?] { [series, issueTitle, volume, issueNumber, writer, summary].map { $0.map(textKey) } }
  static func == (lhs: Self, rhs: Self) -> Bool { lhs.identity == rhs.identity }
  func hash(into hasher: inout Hasher) { hasher.combine(identity) }
}
extension ImportedEpubMetadata {
  private var identity: [[UInt16]?] { [title, author, coverEntryName, description].map { $0.map(textKey) } }
  public static func == (lhs: Self, rhs: Self) -> Bool { lhs.identity == rhs.identity }
  public func hash(into hasher: inout Hasher) { hasher.combine(identity) }
}
