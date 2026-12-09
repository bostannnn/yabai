import CoreModel
import Foundation

public struct TranslationLanguage: Hashable, Sendable {
  public var tag: String
  public var name: String
  public init(tag: String, name: String) {
    self.tag = tag
    self.name = name
  }
  public static func == (a: Self, b: Self) -> Bool {
    textEquals(a.tag, b.tag) && textEquals(a.name, b.name)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(tag))
    hasher.combine(textKey(name))
  }
}
public enum TranslationLanguages {
  public static let BUILT_IN = "en"
  public static func displayName(_ tag: String, inLocale: Locale = .current) -> String {
    // Java names for engine languages where Foundation's English CLDR spelling differs.
    let overrides = ["zh": "Chinese", "or": "Odia", "tl": "Tagalog"]
    let code = Locale.Language(identifier: tag).languageCode?.identifier ?? tag
    let english = inLocale.language.languageCode?.identifier == "en"
    let name =
      (english ? overrides[code] : nil) ?? inLocale.localizedString(forLanguageCode: code) ?? tag
    guard let first = name.first, first.isLowercase else { return name }
    return String(first).capitalized(with: inLocale) + name.dropFirst()
  }
  public static func languages(_ tags: some Collection<String>, inLocale: Locale = .current)
    -> [TranslationLanguage]
  {
    tags.map { TranslationLanguage(tag: $0, name: displayName($0, inLocale: inLocale)) }
      .sorted { textLess($0.name.lowercased(with: inLocale), $1.name.lowercased(with: inLocale)) }
  }
  public static func normalize(_ tag: String?, supported: Set<String>) -> String? {
    guard let tag, !trimmed(tag).isEmpty else { return nil }
    let raw = trimmed(tag)
    let parsed = javaLanguage(raw.replacingOccurrences(of: "_", with: "-", options: .literal))
    let language =
      parsed.isEmpty ? rootLower(raw.components(separatedBy: "-").first ?? raw) : parsed
    let twoLetter =
      language.utf16.count == 3
      ? (bibliographicCodes[language] ?? Locale.LanguageCode(language).identifier(.alpha2)
        ?? language)
      : language
    let modern = ["iw": "he", "in": "id", "ji": "yi"][twoLetter] ?? twoLetter
    return supported.contains(modern) ? modern : supported.contains(twoLetter) ? twoLetter : nil
  }
  public static func resolvePair(
    pickedFrom: String?, bookLanguage: String?, preferences: TranslationPreferences,
    deviceLanguage: String?
  ) -> (from: String, to: String?) {
    let from = pickedFrom ?? bookLanguage ?? BUILT_IN
    let yours = preferences.targetLanguage ?? deviceLanguage ?? BUILT_IN
    return (
      from,
      [yours, preferences.otherLanguage, BUILT_IN].compactMap { $0 }.first { !textEquals($0, from) }
    )
  }
  /// The language portion of Java Locale.forLanguageTag used by book metadata.
  private static func javaLanguage(_ tag: String) -> String {
    let lower = rootLower(tag)
    if let language = grandfatheredLanguages[lower] { return language }
    let subtags = lower.split(separator: "-", omittingEmptySubsequences: false)
    guard let first = subtags.first, (2...8).contains(first.utf8.count), asciiLetters(first) else {
      return ""
    }
    // Java selects the first extended-language subtag rather than its macro-language.
    if first.utf8.count <= 3, let extended = subtags.dropFirst().first,
      extended.utf8.count == 3, asciiLetters(extended)
    {
      return String(extended)
    }
    return first == "und" ? "" : String(first)
  }
  private static func asciiLetters(_ value: Substring) -> Bool {
    value.utf8.allSatisfy { (97...122).contains($0) }
  }
  // Language results from OpenJDK 21 LanguageTag's complete grandfathered table.
  // i-enochian maps to und-x-i-enochian, whose Locale language is empty.
  private static let grandfatheredLanguages = [
    "art-lojban": "jbo", "cel-gaulish": "xtg", "en-gb-oed": "en",
    "i-ami": "ami", "i-bnn": "bnn", "i-default": "en", "i-enochian": "",
    "i-hak": "hak", "i-klingon": "tlh", "i-lux": "lb", "i-mingo": "see",
    "i-navajo": "nv", "i-pwn": "pwn", "i-tao": "tao", "i-tay": "tay", "i-tsu": "tsu",
    "no-bok": "nb", "no-nyn": "nn", "sgn-be-fr": "sfb", "sgn-be-nl": "vgt", "sgn-ch-de": "sgg",
    "zh-guoyu": "cmn", "zh-hakka": "hak", "zh-min": "nan", "zh-min-nan": "nan", "zh-xiang": "hsn",
  ]
  private static let bibliographicCodes = [
    "alb": "sq", "arm": "hy", "baq": "eu", "bur": "my", "chi": "zh", "cze": "cs",
    "dut": "nl", "fre": "fr", "geo": "ka", "ger": "de", "gre": "el", "ice": "is",
    "mac": "mk", "mao": "mi", "may": "ms", "per": "fa", "rum": "ro", "slo": "sk",
    "tib": "bo", "wel": "cy",
  ]
}
