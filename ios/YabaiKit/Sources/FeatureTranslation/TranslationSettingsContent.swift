import CoreModel
import SwiftUI
import YabaiUI

@MainActor @Observable
final class TranslationSettingsState {
  struct LanguageRow {
    let language: TranslationLanguage
    let supporting: String?
    enum Trailing { case none, spinner }
    let trailing: Trailing
  }
  struct Usage {
    let line: String
    let fraction: Double
  }

  static let removalCaption = "To remove a language, open the Settings app › Apps › Translate."
  let service: TranslationService
  let menu: TranslationLanguageMenuState
  var dialog: DeepLKeyDialogState?
  private(set) var target = ""
  private(set) var targetName = ""
  private(set) var openOnSelect = true
  private(set) var languages: [LanguageRow] = []
  private(set) var keyLine: String?
  private(set) var usage: Usage?
  private(set) var onDeepL = false
  private(set) var deepLSupporting = TranslationCopy.DeepLNoKeySupporting
  var hasAccount: Bool { service.deepL != nil }

  init(service: TranslationService) {
    self.service = service
    menu = .init(service.state.value)
    update(service.state.value)
  }

  func observe() async {
    service.refreshInstalledLanguages()
    var hadKey = false
    do {
      for try await state in service.state {
        if Task.isCancelled { return }
        update(state)
        if state.deepL.hasKey && !hadKey { service.deepL?.refreshUsage() }
        hadKey = state.deepL.hasKey
      }
    } catch { return }
  }

  func update(_ state: TranslationState) {
    menu.update(state)
    target = state.yourLanguage
    targetName = TranslationLanguages.displayName(target)
    openOnSelect = state.preferences.openOnSelect
    languages = TranslationLanguages.languages(state.downloaded.union(state.downloading)).map {
      language in
      let downloading = state.downloading.contains(language.tag)
      return LanguageRow(
        language: language,
        supporting: language.tag == TranslationLanguages.BUILT_IN
          ? TranslationCopy.BuiltIn : downloading ? TranslationCopy.Downloading : nil,
        trailing: downloading ? .spinner : .none)
    }
    onDeepL = state.provider == .DeepL
    let account = state.deepL
    deepLSupporting =
      account.hasKey ? TranslationCopy.DeepLSupporting : TranslationCopy.DeepLNoKeySupporting
    keyLine = nil
    usage = nil
    guard hasAccount && account.hasKey else { return }
    keyLine = [TranslationCopy.plan(isFree: account.isFree), account.keyHint].compactMap { $0 }
      .joined(separator: " · ")
    if let value = account.usage, value.limit > 0 {
      usage = Usage(
        line: TranslationCopy.usage(used: value.used, limit: value.limit),
        fraction: Double(min(1, max(0, Float(value.used) / Float(value.limit)))))
    }
  }

  func editKey() {
    if let account = service.deepL { dialog = .init(account: account, hasKey: keyLine != nil) }
  }
  func pick(_ provider: TranslationProvider) {
    if provider == .DeepL && keyLine == nil {
      editKey()
    } else {
      service.updatePreferences { preferences in preferences.copy { $0.provider = provider } }
    }
  }
  func toggle() {
    let next = !openOnSelect
    service.updatePreferences { preferences in preferences.copy { $0.openOnSelect = next } }
  }
  func pickTarget(_ tag: String?) {
    guard let tag else { return }
    service.updatePreferences { preferences in preferences.copy { $0.targetLanguage = tag } }
    service.download(tag: tag)
  }
  func add(_ tag: String?) { if let tag { service.download(tag: tag) } }
}

public struct TranslationSettingsContent: View {
  private let service: TranslationService
  public init(service: TranslationService) { self.service = service }

  public var body: some View {
    TranslationSettingsBody(service: service).id(ObjectIdentifier(service))
  }
}

private struct TranslationSettingsBody: View {
  @State private var state: TranslationSettingsState
  @Environment(\.appTheme) private var theme
  @Environment(\.scenePhase) private var phase
  init(service: TranslationService) { _state = State(initialValue: .init(service: service)) }

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
      AppSettingsGroup(label: TranslationCopy.LanguagesGroup) {
        TranslationLanguageMenu(
          menu: state.menu, purpose: .into, title: TranslationCopy.TranslateInto,
          selected: state.target, onPick: state.pickTarget
        ) {
          AppSettingsRow(
            TranslationCopy.TranslateInto, supporting: TranslationCopy.YourLanguageSupporting,
            value: state.targetName, onClick: { state.menu.show(.into) }, showChevron: false)
        }
        AppSettingsRowDivider(inset: AppSettingsDefaults.dividerInsetNoIcon)
        AppSettingsRow(
          TranslationCopy.OpenOnSelect, supporting: TranslationCopy.OpenOnSelectSupporting,
          onClick: state.toggle, showChevron: false,
          trailing: {
            AppSwitch(
              checked: state.openOnSelect, label: TranslationCopy.OpenOnSelect, onCheckedChange: nil
            )
          })
      }
      if state.hasAccount { providerGroups }
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        AppSettingsGroup(label: TranslationCopy.OnThisTablet) {
          ForEach(Array(state.languages.enumerated()), id: \.element.language.tag) { index, row in
            if index > 0 { AppSettingsRowDivider(inset: AppSettingsDefaults.dividerInsetNoIcon) }
            AppSettingsRow(
              row.language.name, supporting: row.supporting,
              trailing: {
                if row.trailing == .spinner { AppButtonSpinner() }
              })
          }
          if !state.languages.isEmpty { AppSettingsRowDivider() }
          TranslationLanguageMenu(
            menu: state.menu, purpose: .add, title: TranslationCopy.AddLanguage,
            selected: nil, onPick: state.add
          ) {
            AppSettingsRow(
              TranslationCopy.AddLanguage, icon: .Add, onClick: { state.menu.show(.add) },
              showChevron: false)
          }
        }
        Text(TranslationSettingsState.removalCaption).appTextStyle(
          DesignTokens.Typography.bodySmall
        )
        .foregroundStyle(theme.colors[.onSurfaceVariant].color)
      }
    }
    .deepLKeyDialog($state.dialog)
    .task { await state.observe() }
    .onChange(of: phase) { _, next in
      if next == .active { state.service.refreshInstalledLanguages() }
    }
  }

  @ViewBuilder private var providerGroups: some View {
    AppSettingsGroup(label: TranslationCopy.TranslateWith) {
      AppSettingsRow(
        TranslationCopy.DeepL, supporting: state.deepLSupporting, icon: .Public,
        onClick: { state.pick(.DeepL) }, selected: state.onDeepL, showChevron: false,
        trailing: { if state.onDeepL { AppIcon(.Check) } })
      AppSettingsRowDivider()
      AppSettingsRow(
        TranslationCopy.ThisTablet, supporting: TranslationCopy.ThisTabletSupporting,
        icon: .TabletAndroid,
        onClick: { state.pick(.Device) }, selected: !state.onDeepL, showChevron: false,
        trailing: { if !state.onDeepL { AppIcon(.Check) } })
    }
    if let line = state.keyLine {
      AppSettingsGroup(label: TranslationCopy.DeepL) {
        AppSettingsRow(
          TranslationCopy.ApiKey, supporting: line,
          trailing: { AppTextButton(TranslationCopy.Change, action: state.editKey) })
        if let usage = state.usage {
          AppSettingsRowDivider(inset: AppSettingsDefaults.dividerInsetNoIcon)
          AppSettingsRow(
            TranslationCopy.ThisMonth, supporting: usage.line,
            supportingContent: {
              AppProgressBar(fraction: usage.fraction).padding(.top, AppLayout.actionGap)
            })
        }
      }
    }
  }
}
