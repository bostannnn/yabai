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
  private(set) var available: [TranslationLanguage] = []
  private(set) var failed: Set<String> = []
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
    available = TranslationLanguages.languages(state.supported.subtracting(state.downloaded).subtracting(state.downloading))
    failed = state.failed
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
  @State private var showLanguages = false
  @Environment(\.scenePhase) private var phase
  init(service: TranslationService) { _state = State(initialValue: .init(service: service)) }

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      TranslationLanguageMenu(
        menu: state.menu, purpose: .into, title: TranslationCopy.TranslateInto,
        selected: state.target, onPick: state.pickTarget
      ) {
        AppSettingsRow(TranslationCopy.TranslateInto, supporting: state.targetName, icon: .Translate,
          onClick: { state.menu.show(.into) })
      }
      AppSettingsRow(
        TranslationCopy.OpenOnSelect, onClick: state.toggle, showChevron: false,
        trailing: {
          AppSwitch(checked: state.openOnSelect, label: TranslationCopy.OpenOnSelect, onCheckedChange: nil)
        })
      AppSettingsRowDivider()
      if state.hasAccount {
        Text("Translation service").loopText(LoopType.caption).padding(.horizontal, AppLayout.inset)
        AppSegmentedRow {
          AppSegment("On device", selected: !state.onDeepL, loop: true) { state.pick(.Device) }
          AppSegment(TranslationCopy.DeepL, selected: state.onDeepL, loop: true) { state.pick(.DeepL) }
        }.padding(.horizontal, AppLayout.inset)
        AppSettingsRow("DeepL key", supporting: state.keyLine ?? "No key saved", icon: .Public, onClick: state.editKey)
        if let usage = state.usage {
          AppSettingsRow(TranslationCopy.ThisMonth, supporting: usage.line, supportingContent: {
            LoopProgress(fraction: usage.fraction).padding(.top, AppLayout.actionGap)
          })
        }
        AppSettingsRowDivider()
      }
      AppSettingsRow("Device languages",
        supporting: state.languages.isEmpty ? "Manage downloads" : state.languages.map { $0.language.name }.joined(separator: ", "),
        icon: .Download, onClick: { showLanguages = true })
    }
    .modifier(AppSideSheet(isPresented: $showLanguages, title: "Device languages", loop: true) {
      DeviceLanguagesContent(state: state)
    })
    .deepLKeyDialog($state.dialog)
    .task { await state.observe() }
    .onChange(of: phase) { _, next in
      if next == .active { state.service.refreshInstalledLanguages() }
    }
  }
}
