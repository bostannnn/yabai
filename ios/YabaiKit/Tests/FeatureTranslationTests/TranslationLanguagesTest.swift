import Foundation
import Testing

@testable import FeatureTranslation

struct TranslationLanguagesTest {
  let supported: Set<String> = ["en", "ru", "de", "he", "zh", "uk"]
  @Test("book languages become engine tags") func bookLanguagesBecomeEngineTags() {
    for (input, expected) in [
      ("en-GB", "en"), ("ru_RU", "ru"), ("ger", "de"), ("zh-Hant", "zh"), ("iw", "he"),
    ] {
      #expect(TranslationLanguages.normalize(input, supported: supported) == expected)
    }
    #expect(TranslationLanguages.normalize("tlh", supported: supported) == nil)
    #expect(TranslationLanguages.normalize(" ", supported: supported) == nil)
  }
  @Test("an English book translates into your language")
  func anEnglishBookTranslatesIntoYourLanguage() {
    let pair = TranslationLanguages.resolvePair(
      pickedFrom: nil, bookLanguage: "en",
      preferences: TranslationPreferences(targetLanguage: "ru"), deviceLanguage: "en")
    #expect(pair.from == "en" && pair.to == "ru")
  }
  @Test("a book in your language translates into the other one you used")
  func aBookInYourLanguageTranslatesIntoTheOtherOneYouUsed() {
    let pair = TranslationLanguages.resolvePair(
      pickedFrom: nil, bookLanguage: "ru",
      preferences: TranslationPreferences(targetLanguage: "ru", otherLanguage: "de"),
      deviceLanguage: "en")
    #expect(pair.from == "ru" && pair.to == "de")
    let fallback = TranslationLanguages.resolvePair(
      pickedFrom: nil, bookLanguage: "ru",
      preferences: TranslationPreferences(targetLanguage: "ru"), deviceLanguage: "en")
    #expect(fallback.from == "ru" && fallback.to == "en")
  }
  @Test("an English book with English as your language asks for a language")
  func anEnglishBookWithEnglishAsYourLanguageAsksForALanguage() {
    let pair = TranslationLanguages.resolvePair(
      pickedFrom: nil, bookLanguage: "en", preferences: TranslationPreferences(),
      deviceLanguage: "en")
    #expect(pair.from == "en" && pair.to == nil)
  }
  @Test("names are in the app's language") func namesAreInTheAppsLanguage() {
    #expect(TranslationLanguages.displayName("ru", inLocale: Locale(identifier: "en")) == "Russian")
    #expect(
      TranslationLanguages.displayName("uk", inLocale: Locale(identifier: "en")) == "Ukrainian")
  }
  @Test("a word opens the card and finds its sentence") func aWordOpensTheCardAndFindsItsSentence()
  {
    let selection = ReaderTextSelection(
      text: "reluctant", before: "The tram stopped. He was ",
      after: " to leave the warm kitchen. Outside it was dark.")
    #expect(selection.isShort)
    #expect(selection.sentence == "He was reluctant to leave the warm kitchen.")
  }
  @Test("a passage opens the sheet") func aPassageOpensTheSheet() {
    #expect(!ReaderTextSelection(text: "one two three four").isShort)
    #expect(ReaderTextSelection(text: "one two three").isShort)
  }
  @Test("phases follow what is on the tablet") func phasesFollowWhatIsOnTheTablet() {
    let state = TranslationState(loaded: true, downloaded: ["en"])
    #expect(nextPhase(from: "en", to: "ru", state: state) == .NeedsDownload(["ru"]))
    #expect(
      nextPhase(from: "en", to: "ru", state: state.copy { $0.downloading = ["ru"] })
        == .Downloading(["ru"]))
    #expect(
      nextPhase(from: "en", to: "ru", state: state.copy { $0.failed = ["ru"] })
        == .Failed(.Download))
    #expect(
      nextPhase(from: "en", to: "ru", state: state.copy { $0.downloaded = ["en", "ru"] }) == nil)
    #expect(nextPhase(from: "en", to: nil, state: state) == .PickLanguage)
  }
}
