import CoreModel
import SwiftUI
import YabaiUI

@MainActor @Observable
final class TranslationLanguageMenuState {
  enum Purpose { case from, into, add }
  private(set) var open: Purpose?
  private(set) var query = ""
  private var rememberedFromQuery = ""
  private(set) var installed: [TranslationLanguage] = []
  private(set) var available: [TranslationLanguage] = []
  private(set) var downloading: Set<String> = []
  private var languages: [TranslationLanguage] = []
  private var downloaded: Set<String> = []
  private var supported: Set<String> = []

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
    if purpose == nil && (open == .from || open == nil) { rememberedFromQuery = "" }
    open = purpose
    if purpose != nil || !query.isEmpty { filter(purpose == .from ? rememberedFromQuery : "") }
  }

  func pick(_ tag: String?, onPick: (String?) -> Void) {
    if tag == nil && open == .from {
      // Kotlin's extra row closes the pill without dismissing its remembered search.
      rememberedFromQuery = query
      open = nil
    } else {
      show(nil)
    }
    onPick(tag)
  }
}

struct TranslationLanguageMenu<Label: View>: View {
  let menu: TranslationLanguageMenuState
  let purpose: TranslationLanguageMenuState.Purpose
  let title: String
  let selected: String?
  let onPick: (String?) -> Void
  @ViewBuilder let label: () -> Label

  var body: some View {
    AppMenu(
      expanded: Binding(
        get: { menu.open == purpose },
        set: { visible in
          if visible { menu.show(purpose) } else if menu.open == purpose { menu.show(nil) }
        }), label: label
    ) {
      menuContent
    }
  }

  @ViewBuilder var menuContent: some View {
    AppMenuHeading(title)
    AppSearchField(
      query: Binding(get: { menu.query }, set: menu.filter),
      placeholder: TranslationCopy.FindLanguage
    )
    .padding(.horizontal, AppLayout.menuInset).padding(.vertical, AppLayout.headingGap)
    ScrollView {
      LazyVStack(alignment: .leading, spacing: .zero) {
        if purpose == .from {
          AppMenuChoiceItem(TranslationCopy.TheBooksLanguage, selected: false) {
            menu.pick(nil, onPick: onPick)
          }
        }
        if !menu.installed.isEmpty { AppMenuHeading(TranslationCopy.OnThisTablet) }
        ForEach(menu.installed, id: \.tag) { language in
          AppMenuChoiceItem(language.name, selected: selected == language.tag) {
            menu.pick(language.tag, onPick: onPick)
          }
        }
        if !menu.available.isEmpty { AppMenuHeading(TranslationCopy.DownloadHeading) }
        ForEach(menu.available, id: \.tag) { language in
          AppMenuItem(
            language.name,
            supporting: menu.downloading.contains(language.tag)
              ? TranslationCopy.Downloading : nil,
            trailingIcon: .Download
          ) { menu.pick(language.tag, onPick: onPick) }
          .accessibilityHint(TranslationCopy.downloadLanguage(name: language.name))
        }
      }
    }.frame(width: AppLayout.menuWidth).frame(
      idealHeight: AppLayout.listPaneWidth, maxHeight: AppLayout.listPaneWidth)
  }
}
