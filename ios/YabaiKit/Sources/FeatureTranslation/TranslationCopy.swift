import Foundation

public enum TranslationCopy {
  public static let Translate = "Translate"
  public static let Translation = "Translation"
  public static let From = "From"
  public static let FromTheBook = "From · the book"
  public static let To = "To"
  public static let TheBooksLanguage = "The book's language"
  public static let TranslateFrom = "Translate from"
  public static let OpenOnSelect = "Open when I select text"
  public static let OpenOnSelectSupporting = "Off: select text, then tap Translate"
  public static let TranslateInto = "Translate into"
  public static let Swap = "Swap languages"
  public static let Close = "Close"
  public static let FindLanguage = "Find a language"
  public static let OnThisTablet = "On this tablet"
  public static let DownloadHeading = "Download · about 30 MB each"
  public static let Downloading = "Downloading"
  public static let OnThisDevice = "Translated on this device"
  public static let Copy = "Copy"
  public static let CopyTranslation = "Copy translation"
  public static let OpenFull = "Open full"
  public static let OpenIn = "Open in…"
  public static let Selected = "Selected"
  public static let InThisSentence = "In this sentence"
  public static let NotNow = "Not now"
  public static let Download = "Download"
  public static let TryAgain = "Try again"
  public static let Hide = "Hide"
  public static let KeepReading = "You can keep reading; the translation follows."
  public static let PickTo = "Pick a language to translate into."
  public static let CouldntTranslate = "Couldn't translate this"
  public static let DownloadFailed =
    "The download didn't finish. Check the connection and try again."
  public static let TranslateFailed =
    "Something went wrong on this tablet. Try again, or open it in another app."
  public static let BuiltIn = "Built in"
  public static let Remove = "Remove"
  public static let AddLanguage = "Add a language"
  public static let YourLanguageSupporting = "Your language, used unless you pick another"
  public static let LanguagesGroup = "Languages"
  public static let Copied = "Copied"
  public static let TranslateWith = "Translate with"
  public static let DeepL = "DeepL"
  public static let ThisTablet = "This tablet"
  public static let AddDeepL = "Add DeepL…"
  public static let DeepLSupporting =
    "Better wording. Sends the selected text and its sentence to DeepL"
  public static let DeepLNoKeySupporting = "Better wording, online. Add your own key to use it"
  public static let ThisTabletSupporting = "Private and offline. Used whenever DeepL can't help"
  public static let ApiKey = "API key"
  public static let Change = "Change"
  public static let ThisMonth = "This month"
  public static let DeepLDialogTitle = "Translate with DeepL"
  public static let DeepLDialogBody =
    "DeepL words translations better than the tablet does, especially whole sentences. "
    + "It needs your own key: DeepL's free API plan allows 500,000 characters a month."
  public static let DeepLKeyWhere = "deepl.com › Account › API Keys. Kept on this tablet only"
  public static let DeepLPrivacy =
    "What you select, and the sentence around it, goes to DeepL. Nothing else from your books does."
  public static let CheckAndSave = "Check and save"
  public static let Cancel = "Cancel"
  public static let RemoveKey = "Remove key"
  public static let DeepLFailedTranslate =
    "DeepL couldn't translate this, and the languages aren't on this tablet yet. "
    + "Try again, or switch to This tablet below."
  public static func plan(isFree: Bool) -> String { isFree ? "Free plan" : "Pro plan" }
  public static func usage(used: Int64, limit: Int64) -> String {
    let formatter = NumberFormatter()
    formatter.locale = .current
    formatter.numberStyle = .decimal
    formatter.maximumFractionDigits = 0
    return
      "\(formatter.string(from: NSNumber(value: used)) ?? String(used)) of \(formatter.string(from: NSNumber(value: limit)) ?? String(limit)) characters"
  }
  public static func fellBack(failure: DeepLFailure, from: String, to: String) throws -> String {
    switch failure {
    case .Unreachable: return "DeepL couldn't be reached, so this tablet translated."
    case .LimitReached:
      return "DeepL's characters for this month are used up, so this tablet translated."
    case .KeyRefused:
      return "DeepL refused the key, so this tablet translated. Check it in Settings › Translation."
    case .LanguageMissing:
      guard let missing = [from, to].first(where: { !DeepLLanguages.supports($0) }) else {
        throw TranslationCopyError.noMissingLanguage
      }
      return
        "DeepL doesn't translate \(TranslationLanguages.displayName(missing)), so this tablet did."
    case .Other: return "DeepL couldn't translate this, so this tablet did."
    }
  }
  public static func keyProblem(failure: DeepLFailure) -> String {
    switch failure {
    case .KeyRefused: "DeepL didn't accept this key. Copy it again from your DeepL account."
    case .Unreachable: "DeepL couldn't be reached. Check the connection and try again."
    case .LimitReached: "This key's characters for the month are used up."
    case .LanguageMissing, .Other: "DeepL said no. Check the key and try again."
    }
  }
  public static func downloadTitle(names: [String]) -> String {
    "Translate \(names.joined(separator: " and ")) on this tablet?"
  }
  public static func downloadBody(count: Int) -> String {
    count == 1
      ? "A one-time download of about 30 MB. After that it works with no internet."
      : "A one-time download of about 30 MB each. After that it works with no internet."
  }
  public static func gettingReady(names: [String]) -> String {
    "Getting \(names.joined(separator: " and ")) ready"
  }
  public static func downloadLanguage(name: String) -> String { "Download \(name)" }
  public static func hubSummary(state: TranslationState) -> String {
    let into = "Into \(TranslationLanguages.displayName(state.yourLanguage))"
    if !state.loaded { return into }
    let count = state.downloaded.count
    return "\(into) · \(count) \(count == 1 ? "language" : "languages") on this tablet"
  }
}
public enum TranslationCopyError: Error { case noMissingLanguage }
public func translationHubSummary(state: TranslationState) -> String {
  TranslationCopy.hubSummary(state: state)
}
