import CoreModel
import Foundation
import Testing

@testable import FeatureTranslation

struct AddedLanguageAndSelectionTests {
  @Test func addedNormalizeEveryBibliographicCode() {
    let codes = [
      "alb": "sq", "arm": "hy", "baq": "eu", "bur": "my", "chi": "zh", "cze": "cs", "dut": "nl",
      "fre": "fr", "geo": "ka", "ger": "de", "gre": "el", "ice": "is", "mac": "mk", "mao": "mi",
      "may": "ms", "per": "fa", "rum": "ro", "slo": "sk", "tib": "bo", "wel": "cy",
    ]
    for (input, expected) in codes {
      #expect(TranslationLanguages.normalize(input, supported: Set(codes.values)) == expected)
    }
  }
  @Test func addedNormalizeTerminologicCodesAliasesAndRegions() {
    let codes = [
      "eng": "en", "rus": "ru", "deu": "de", "fra": "fr", "spa": "es", "jpn": "ja", "zho": "zh",
      "ukr": "uk", "por": "pt", "ita": "it", "iw": "he", "in": "id", "ji": "yi", "en_US": "en",
      "ru_RU": "ru", "zh-Hant": "zh", "  FRA  ": "fr",
    ]
    for (input, expected) in codes {
      #expect(TranslationLanguages.normalize(input, supported: Set(codes.values)) == expected)
    }
    #expect(TranslationLanguages.normalize(nil, supported: ["en"]) == nil)
    #expect(TranslationLanguages.normalize("ji", supported: ["ji"]) == "ji")
  }
  // Expected languages and normalization were checked with local OpenJDK 21 Locale.forLanguageTag.
  @Test func addedNormalizeJavaBookLanguageTags() {
    let supported: Set<String> = ["en", "zh", "no", "pt", "sr", "de", "tlh"]
    let rows: [(String, String, String?)] = [
      ("zh-cmn", "cmn", nil), ("zh-yue", "yue", nil),
      ("no-bok", "nb", nil), ("no-nyn", "nn", nil),
      ("en-GB", "en", "en"), ("pt-BR", "pt", "pt"), ("zh-Hant", "zh", "zh"),
      ("sr-Latn-RS", "sr", "sr"), ("EN", "en", "en"), ("de_DE", "de", "de"),
      ("i-klingon", "tlh", "tlh"),
    ]
    for (tag, javaLanguage, expected) in rows {
      #expect(TranslationLanguages.normalize(tag, supported: supported) == expected, "Tag: \(tag)")
      #expect(
        TranslationLanguages.normalize(tag, supported: [javaLanguage]) == javaLanguage,
        "Tag: \(tag)")
    }
  }
  @Test func addedNormalizeJavaGrandfatheredTags() {
    // i-enochian has an empty Java language, so Kotlin falls back to "i".
    let rows = [
      ("art-lojban", "jbo"), ("cel-gaulish", "xtg"), ("en-GB-oed", "en"),
      ("i-ami", "ami"), ("i-bnn", "bnn"), ("i-default", "en"), ("i-enochian", "i"),
      ("i-hak", "hak"), ("i-klingon", "tlh"), ("i-lux", "lb"), ("i-mingo", "see"),
      ("i-navajo", "nv"), ("i-pwn", "pwn"), ("i-tao", "tao"), ("i-tay", "tay"),
      ("i-tsu", "tsu"), ("no-bok", "nb"), ("no-nyn", "nn"), ("sgn-BE-FR", "sfb"),
      ("sgn-BE-NL", "vgt"), ("sgn-CH-DE", "sgg"), ("zh-guoyu", "cmn"),
      ("zh-hakka", "hak"), ("zh-min", "nan"), ("zh-min-nan", "nan"), ("zh-xiang", "hsn"),
    ]
    for (tag, expected) in rows {
      #expect(TranslationLanguages.normalize(tag, supported: [expected]) == expected, "Tag: \(tag)")
      #expect(
        TranslationLanguages.normalize(rootUpper(tag), supported: [expected]) == expected,
        "Tag: \(tag)")
    }
  }
  @Test func addedNBSPIsNotAWordBoundaryAndSurvivesInSentence() {
    let selection = ReaderTextSelection(
      text: "un deux trois\u{00a0}!", before: "Il dit ", after: " Puis part.")
    #expect(selection.words == 3)
    #expect(selection.isShort)
    #expect(selection.sentence == "Il dit un deux trois\u{00a0}! Puis part.")
    #expect(
      ReaderTextSelection(text: "\u{00a0} one\t two\nthree\u{000b}four\u{000c}five\rsix \u{00a0}")
        .words == 6)
  }
  @Test func addedSentenceLimitIsExactly400UTF16Units() {
    let atLimit = ReaderTextSelection(
      text: "word", before: String(repeating: "a", count: 394) + " ", after: ".")
    #expect(atLimit.sentence?.utf16.count == 400)
    #expect(atLimit.copy { $0.before += "a" }.sentence == nil)
    // One emoji is two UTF-16 units, even though it is one Swift Character.
    let astral = ReaderTextSelection(
      text: "word", before: String(repeating: "a", count: 392) + "😀 ", after: ".")
    #expect(astral.sentence?.utf16.count == 400)
    #expect(astral.copy { $0.before += "a" }.sentence == nil)
  }
  @Test func addedSentenceBoundariesAndASCIIWhitespace() {
    #expect(ReaderTextSelection(text: "word").sentence == nil)
    #expect(
      ReaderTextSelection(text: "word", before: "Old?  New\t", after: "\rhere! After").sentence
        == "New word here!")
    #expect(
      ReaderTextSelection(text: "word", before: "Old… New ", after: " here\nNext").sentence
        == "New word here")
    #expect(ReaderTextSelection(text: " \t\n").words == 0)
  }
  @Test func addedLanguageNamesAndLocaleAwareOrdering() {
    let en = Locale(identifier: "en")
    #expect(
      TranslationLanguages.languages(["ru", "de", "uk", "zh"], inLocale: en).map(\.name) == [
        "Chinese", "German", "Russian", "Ukrainian",
      ])
    #expect(TranslationLanguages.displayName("ru", inLocale: Locale(identifier: "ru")) == "Русский")
    let locale = Locale(identifier: "tr")
    let names = TranslationLanguages.languages(["en", "es", "it", "ru"], inLocale: locale).map(
      \.name)
    #expect(
      names == names.sorted { textLess($0.lowercased(with: locale), $1.lowercased(with: locale)) })
  }
  @Test func addedSelectionEqualityAndHashingUseLiteralUTF16() {
    let first = ReaderTextSelection(text: "é")
    let second = ReaderTextSelection(text: "e\u{301}")
    #expect(first != second)
    #expect(Set([first, second]).count == 2)
    #expect(
      TranslationPhase.Done(translation: "é", sentence: nil)
        != .Done(translation: "e\u{301}", sentence: nil))
  }
  @Test func addedAppleLanguageTagMappingIsPure() {
    #expect(AppleTranslationEngine.tag(for: Locale.Language(identifier: "zh-Hans")) == "zh")
    #expect(AppleTranslationEngine.tag(for: Locale.Language(identifier: "zh-Hant")) == "zh")
    #expect(AppleTranslationEngine.tag(for: Locale.Language(identifier: "eng")) == "en")
    #expect(
      AppleTranslationEngine.tags(for: [
        Locale.Language(identifier: "zh-Hans"), Locale.Language(identifier: "zh-Hant"),
        Locale.Language(identifier: "en-GB"),
      ]) == ["zh", "en"])
    for tag in ["en", "ru", "de", "zh", "he", "uk"] {
      #expect(AppleTranslationEngine.tag(for: AppleTranslationEngine.language(for: tag)) == tag)
    }
  }
}
