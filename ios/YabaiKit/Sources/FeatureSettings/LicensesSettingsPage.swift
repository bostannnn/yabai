import CoreModel
import Foundation

internal let ThirdPartyNoticesAssetName = "THIRD_PARTY_NOTICES.md"

internal struct NoticeComponent: Hashable, Sendable {
  internal var name: String
  internal var about: String?
  internal var paragraphs: [String]
  internal var includesFullText: Bool
  internal init(
    name: String,
    about: String?,
    paragraphs: [String],
    includesFullText: Bool
  ) {
    self.name = name
    self.about = about
    self.paragraphs = paragraphs
    self.includesFullText = includesFullText
  }
  internal static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.name) == textKey(rhs.name)
      && lhs.about.map(textKey) == rhs.about.map(textKey)
      && lhs.paragraphs.map(textKey) == rhs.paragraphs.map(textKey)
      && lhs.includesFullText == rhs.includesFullText
  }
  internal func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.name))
    hasher.combine(self.about.map(textKey))
    hasher.combine(self.paragraphs.map(textKey))
    hasher.combine(self.includesFullText)
  }
}

internal struct ThirdPartyNotices: Hashable, Sendable {
  internal var components: [NoticeComponent]
  internal var fullText: [NoticeBlock]
  internal init(
    components: [NoticeComponent],
    fullText: [NoticeBlock]
  ) {
    self.components = components
    self.fullText = fullText
  }
}

internal enum NoticeBlock: Hashable, Sendable {
  case heading(String)
  case paragraph(String)
  case rule
  static func == (lhs: Self, rhs: Self) -> Bool {
    switch (lhs, rhs) {
    case (.heading(let a), .heading(let b)), (.paragraph(let a), .paragraph(let b)):
      textEquals(a, b)
    case (.rule, .rule): true
    default: false
    }
  }
  func hash(into hasher: inout Hasher) {
    switch self {
    case .heading(let text):
      hasher.combine(0)
      hasher.combine(textKey(text))
    case .paragraph(let text):
      hasher.combine(1)
      hasher.combine(textKey(text))
    case .rule: hasher.combine(2)
    }
  }
}

internal func parseThirdPartyNotices(_ markdown: String) -> ThirdPartyNotices {
  let blocks = parseNoticeBlocks(markdown)
  let ruleIndex = blocks.firstIndex(of: .rule) ?? blocks.count
  var components: [NoticeComponent] = []
  for block in blocks.prefix(ruleIndex) {
    switch block {
    case .heading(let heading):
      let open = heading.range(of: "(", options: .literal)
      let name = trimmed(open.map { String(heading[..<$0.lowerBound]) } ?? heading)
      let suffix = open.map { String(heading[$0.upperBound...]) } ?? ""
      let close = suffix.range(of: ")", options: .literal)
      let about = nonblank(trimmed(close.map { String(suffix[..<$0.lowerBound]) } ?? suffix))
      let capitalized = about.map { text in
        rootUpper(String(decoding: text.utf16.prefix(1), as: UTF16.self))
          + String(decoding: text.utf16.dropFirst(), as: UTF16.self)
      }
      components.append(
        NoticeComponent(name: name, about: capitalized, paragraphs: [], includesFullText: false))
    case .paragraph(let text):
      if var last = components.popLast() {
        last.paragraphs.append(text)
        last.includesFullText =
          last.includesFullText
          || text.range(of: "full text follows", options: [.literal, .caseInsensitive]) != nil
        components.append(last)
      }
    case .rule: break
    }
  }
  return ThirdPartyNotices(components: components, fullText: Array(blocks.dropFirst(ruleIndex + 1)))
}

internal func parseNoticeBlocks(_ markdown: String) -> [NoticeBlock] {
  var blocks: [NoticeBlock] = []
  var paragraph = ""
  func flushParagraph() {
    if !paragraph.isEmpty {
      blocks.append(.paragraph(paragraph))
      paragraph = ""
    }
  }
  // Kotlin lineSequence recognizes CRLF, LF and CR, not the extra Unicode newline scalars.
  let lines = markdown.replacingOccurrences(of: "\r\n", with: "\n", options: .literal)
    .replacingOccurrences(of: "\r", with: "\n", options: .literal).components(separatedBy: "\n")
  for rawLine in lines {
    let line = trimmed(rawLine)
    if line.isEmpty || literalPrefix(line, "# ") {
      flushParagraph()
    } else if literalPrefix(line, "#") {
      flushParagraph()
      blocks.append(
        .heading(trimmed(String(decoding: line.utf16.drop(while: { $0 == 35 }), as: UTF16.self))))
    } else if line.utf16.count >= 3 && line.utf16.allSatisfy({ $0 == 45 }) {
      flushParagraph()
      if blocks.last != .rule { blocks.append(.rule) }
    } else {
      if !paragraph.isEmpty { paragraph += " " }
      paragraph += line.replacingOccurrences(of: "`", with: "'", options: .literal)
    }
  }
  flushParagraph()
  return blocks
}
