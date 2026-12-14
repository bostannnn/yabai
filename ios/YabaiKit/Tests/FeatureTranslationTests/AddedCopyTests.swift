import Foundation
import Testing

@testable import FeatureTranslation

struct AddedCopyTests {
  @Test func addedCopyRetainsKotlinWordingAndBranches() throws {
    #expect(TranslationCopy.plan(isFree: true) == "Free plan")
    #expect(TranslationCopy.plan(isFree: false) == "Pro plan")
    #expect(
      TranslationCopy.downloadTitle(names: ["English", "Russian"])
        == "Translate English and Russian on this iPhone?")
    #expect(
      TranslationCopy.downloadBody(count: 1)
        == "A one-time download. After that it works with no internet.")
    #expect(
      TranslationCopy.downloadBody(count: 2)
        == "A one-time download. After that it works with no internet.")
    #expect(
      TranslationCopy.gettingReady(names: ["Russian", "German"])
        == "Getting Russian and German ready")
    #expect(TranslationCopy.downloadLanguage(name: "Russian") == "Download Russian")
    #expect(
      try TranslationCopy.fellBack(failure: .Unreachable, from: "en", to: "ru")
        == "DeepL couldn't be reached, so this iPhone translated.")
    #expect(
      try TranslationCopy.fellBack(failure: .LimitReached, from: "en", to: "ru")
        == "DeepL's characters for this month are used up, so this iPhone translated.")
    #expect(
      try TranslationCopy.fellBack(failure: .KeyRefused, from: "en", to: "ru")
        == "DeepL refused the key, so this iPhone translated. Check it in Settings › Translation.")
    #expect(
      try TranslationCopy.fellBack(failure: .LanguageMissing, from: "he", to: "ru")
        == "DeepL doesn't translate \(TranslationLanguages.displayName("he")), so this iPhone did.")
    #expect(
      try TranslationCopy.fellBack(failure: .Other, from: "en", to: "ru")
        == "DeepL couldn't translate this, so this iPhone did.")
    #expect(throws: TranslationCopyError.noMissingLanguage) {
      try TranslationCopy.fellBack(failure: .LanguageMissing, from: "en", to: "ru")
    }
    #expect(
      TranslationCopy.keyProblem(failure: .KeyRefused)
        == "DeepL didn't accept this key. Copy it again from your DeepL account.")
    #expect(
      TranslationCopy.keyProblem(failure: .Unreachable)
        == "DeepL couldn't be reached. Check the connection and try again.")
    #expect(
      TranslationCopy.keyProblem(failure: .LimitReached)
        == "This key's characters for the month are used up.")
    #expect(
      TranslationCopy.keyProblem(failure: .LanguageMissing)
        == "DeepL said no. Check the key and try again.")
    #expect(
      TranslationCopy.keyProblem(failure: .Other) == "DeepL said no. Check the key and try again.")
    let name = TranslationLanguages.displayName("en")
    #expect(translationHubSummary(state: TranslationState()) == "Into \(name)")
    #expect(
      translationHubSummary(state: TranslationState(loaded: true, downloaded: ["en"]))
        == "Into \(name) · 1 language on this iPhone")
    #expect(
      translationHubSummary(state: TranslationState(loaded: true, downloaded: ["en", "ru"]))
        == "Into \(name) · 2 languages on this iPhone")
    #expect(TranslationCopy.usage(used: 10, limit: 50) == "10 of 50 characters")
  }
}
