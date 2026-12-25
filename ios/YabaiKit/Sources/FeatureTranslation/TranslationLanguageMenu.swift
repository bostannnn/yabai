import CoreModel
import SwiftUI
import YabaiUI

@MainActor @Observable
final class TranslationLanguageMenuState {
  enum Purpose { case from, into, add }
  private(set) var open: Purpose?
  /// What the sheet was opened for, kept while it leaves.
  private(set) var shown = Purpose.into
  private(set) var query = ""
  private(set) var installed: [TranslationLanguage] = []
  private(set) var available: [TranslationLanguage] = []
  private(set) var downloading: Set<String> = []
  private var languages: [TranslationLanguage] = []
  private var downloaded: Set<String> = []
  private var supported: Set<String> = []
  private var picked: (() -> Void)?

  init(_ state: TranslationState) { update(state) }

  func update(_ state: TranslationState) {
    if supported != state.supported {
      supported = state.supported
      languages = []
    }
    downloaded = state.downloaded
    downloading = state.downloading
    if open != nil { filter(query) }
  }

  func filter(_ value: String) {
    if languages.isEmpty { languages = TranslationLanguages.languages(supported) }
    query = value
    let needle = trimmed(value)
    let matches = languages.filter { language in
      needle.isEmpty || Self.contains(language.name, needle)
        || Self.contains(language.nativeName, needle)
    }
    installed = matches.filter { downloaded.contains($0.tag) }
    available = matches.filter { !downloaded.contains($0.tag) }
  }

  // Kotlin contains(ignoreCase = true) compares equal-length regions using simple case folding.
  private static func contains(_ name: String, _ needle: String) -> Bool {
    let length = needle.utf16.count
    let units = textKey(name)
    guard length <= units.count else { return false }
    return (0...(units.count - length)).contains { offset in
      caseInsensitiveCompare(
        String(decoding: units.dropFirst(offset).prefix(length), as: UTF16.self), needle) == 0
    }
  }

  func show(_ purpose: Purpose?) {
    picked = nil
    open = purpose
    if let purpose {
      shown = purpose
      filter("")
    }
  }

  /// A choice can change the card or sheet that this list stands on, so it waits until the list has left.
  func pick(_ tag: String?, onPick: @escaping (String?) -> Void) {
    show(nil)
    picked = { onPick(tag) }
  }

  func left() {
    let apply = picked
    picked = nil
    apply?()
  }
}

extension View {
  /// Attach outside any measured or scrolling content: the keyboard must not swap the presenter out.
  func translationLanguageMenu(
    _ menu: TranslationLanguageMenuState, title: String, selected: String?,
    onPick: @escaping (String?) -> Void
  ) -> some View {
    modifier(AppSideSheet(
      isPresented: Binding(
        get: { menu.open != nil }, set: { visible in if !visible { menu.show(nil) } }),
      title: "Choose language", subtitle: title, scrollsContent: false, onDismiss: menu.left, loop: true
    ) {
      TranslationLanguageList(menu: menu, selected: selected, onPick: onPick)
    })
  }
}

struct TranslationLanguageList: View {
  let menu: TranslationLanguageMenuState
  let selected: String?
  let onPick: (String?) -> Void

  var body: some View {
    VStack(spacing: .zero) {
      AppSearchField(
        query: Binding(get: { menu.query }, set: menu.filter), placeholder: TranslationCopy.FindLanguage
      ).padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.headingGap)
      ScrollView {
        LazyVStack(alignment: .leading, spacing: .zero) {
          if menu.shown == .from && menu.query.isEmpty {
            row(TranslationCopy.TheBooksLanguage, tag: nil, chosen: false)
          }
          if !menu.installed.isEmpty {
            LanguageHeading(title: TranslationCopy.OnThisTablet, count: menu.installed.count)
              .padding(.vertical, AppLayout.gridGap)
          }
          ForEach(menu.installed, id: \.tag, content: row)
          if !menu.available.isEmpty {
            LanguageHeading(title: TranslationCopy.AvailableToDownload, count: menu.available.count)
              .padding(.vertical, AppLayout.gridGap)
          }
          ForEach(menu.available, id: \.tag) { language in
            row(language).accessibilityHint(TranslationCopy.downloadLanguage(name: language.name))
          }
          if menu.installed.isEmpty && menu.available.isEmpty {
            Text("No matching languages").loopText(LoopType.body).padding(.vertical, AppLayout.gridGap)
          }
        }.padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.gridGap)
      }.appSheetScrollContent()
    }
  }

  private func row(_ language: TranslationLanguage) -> some View {
    row(language.name, native: language.nativeName, tag: language.tag, chosen: selected == language.tag)
  }

  private func row(_ name: String, native: String? = nil, tag: String?, chosen: Bool) -> some View {
    AppCoverButton(name, action: { menu.pick(tag, onPick: onPick) }) {
      VStack(spacing: .zero) {
        HStack(spacing: AppLayout.controlInset) {
          LanguageNames(name: name, native: native, selected: chosen)
          if let tag, menu.downloading.contains(tag) { AppButtonSpinner() } else { AppCheckBox(checked: chosen) }
        }.padding(.vertical, AppLayout.gridGap)
        AppDivider()
      }
    }.accessibilityValue(tag.map(menu.downloading.contains) == true ? TranslationCopy.Downloading : native ?? "")
      .accessibilityAddTraits(chosen ? .isSelected : [])
  }
}
