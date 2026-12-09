import CoreGraphics
import CoreModel
import Foundation

public struct ReaderTextSelection: Hashable, Sendable, ModelCopying {
  public var text: String
  public var before: String
  public var after: String
  public var bookLanguage: String?
  public var bounds: CGRect?
  public var followsSelection: Bool
  public init(
    text: String, before: String = "", after: String = "", bookLanguage: String? = nil,
    bounds: CGRect? = nil, followsSelection: Bool = false
  ) {
    self.text = text
    self.before = before
    self.after = after
    self.bookLanguage = bookLanguage
    self.bounds = bounds
    self.followsSelection = followsSelection
  }
  public static let ShortSelectionWords = 3
  private static let whitespace = CharacterSet(charactersIn: " \t\n\u{000B}\u{000C}\r")
  public var words: Int {
    trimmed(text).components(separatedBy: Self.whitespace).filter { !$0.isEmpty }.count
  }
  public var isShort: Bool { (1...Self.ShortSelectionWords).contains(words) }
  public var sentence: String? {
    let ends: Set<UInt16> = [46, 33, 63, 0x2026, 10]
    let beforeUnits = Array(before.utf16)
    let afterUnits = Array(after.utf16)
    let start = String(
      decoding: beforeUnits.dropFirst((beforeUnits.lastIndex { ends.contains($0) } ?? -1) + 1),
      as: UTF16.self)
    let end = String(
      decoding: afterUnits.prefix(
        (afterUnits.firstIndex { ends.contains($0) }).map { $0 + 1 } ?? afterUnits.count),
      as: UTF16.self)
    // Java's regex \\s+ is ASCII; NBSP remains part of a word and sentence.
    let raw = start + text + end
    let parts = raw.components(separatedBy: Self.whitespace).filter { !$0.isEmpty }
    let sentence = trimmed(parts.joined(separator: " "))
    return sentence.utf16.count > trimmed(text).utf16.count && sentence.utf16.count <= 400
      ? sentence : nil
  }
  public static func == (a: Self, b: Self) -> Bool {
    textEquals(a.text, b.text) && textEquals(a.before, b.before) && textEquals(a.after, b.after)
      && a.bookLanguage.map(textKey) == b.bookLanguage.map(textKey) && a.bounds == b.bounds
      && a.followsSelection == b.followsSelection
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(text))
    hasher.combine(textKey(before))
    hasher.combine(textKey(after))
    hasher.combine(bookLanguage.map(textKey))
    hasher.combine(bounds != nil)
    if let bounds {
      hasher.combine(bounds.origin.x)
      hasher.combine(bounds.origin.y)
      hasher.combine(bounds.size.width)
      hasher.combine(bounds.size.height)
    }
    hasher.combine(followsSelection)
  }
}
public enum TranslationPhase: Hashable, Sendable {
  case PickLanguage
  case NeedsDownload([String])
  case Downloading([String])
  case Translating
  case Done(
    translation: String, sentence: String?, by: TranslationProvider = .Device,
    fallback: DeepLFailure? = nil)
  case Failed(TranslationFailure)

  public static func == (a: Self, b: Self) -> Bool {
    switch (a, b) {
    case (.PickLanguage, .PickLanguage), (.Translating, .Translating): true
    case (.NeedsDownload(let a), .NeedsDownload(let b)), (.Downloading(let a), .Downloading(let b)):
      a.map(textKey) == b.map(textKey)
    case (.Done(let a, let s, let p, let f), .Done(let b, let t, let q, let g)):
      textEquals(a, b) && s.map(textKey) == t.map(textKey) && p == q && f == g
    case (.Failed(let a), .Failed(let b)): a == b
    default: false
    }
  }
  public func hash(into hasher: inout Hasher) {
    switch self {
    case .PickLanguage: hasher.combine(0)
    case .NeedsDownload(let tags):
      hasher.combine(1)
      hasher.combine(tags.map(textKey))
    case .Downloading(let tags):
      hasher.combine(2)
      hasher.combine(tags.map(textKey))
    case .Translating: hasher.combine(3)
    case .Done(let text, let sentence, let provider, let fallback):
      hasher.combine(4)
      hasher.combine(textKey(text))
      hasher.combine(sentence.map(textKey))
      hasher.combine(provider)
      hasher.combine(fallback)
    case .Failed(let reason):
      hasher.combine(5)
      hasher.combine(reason)
    }
  }
}
public enum TranslationFailure: Hashable, Sendable { case Download, Translate, DeepL }
public struct TextSelectionTranslation: Hashable, Sendable {
  public var selection: ReaderTextSelection
  public var from: String
  public var to: String?
  public var phase: TranslationPhase
  public init(selection: ReaderTextSelection, from: String, to: String?, phase: TranslationPhase) {
    self.selection = selection
    self.from = from
    self.to = to
    self.phase = phase
  }
  public static func == (a: Self, b: Self) -> Bool {
    a.selection == b.selection && textEquals(a.from, b.from)
      && a.to.map(textKey) == b.to.map(textKey) && a.phase == b.phase
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(selection)
    hasher.combine(textKey(from))
    hasher.combine(to.map(textKey))
    hasher.combine(phase)
  }
}
public func nextPhase(from: String, to: String?, state: TranslationState) -> TranslationPhase? {
  guard let to else { return .PickLanguage }
  let missing =
    state.usesDeepL(from: from, to: to)
    ? [] : distinctText([from, to]).filter { !state.downloaded.contains($0) }
  if missing.isEmpty { return nil }
  if missing.contains(where: state.downloading.contains) { return .Downloading(missing) }
  if missing.contains(where: state.failed.contains) { return .Failed(.Download) }
  return .NeedsDownload(missing)
}
