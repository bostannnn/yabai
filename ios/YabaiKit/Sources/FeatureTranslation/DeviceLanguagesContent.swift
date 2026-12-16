import SwiftUI
import YabaiUI

struct DeviceLanguagesContent: View {
  let state: TranslationSettingsState
  @State private var query = ""
  @Environment(\.loopColors) private var colors

  var body: some View {
    let local = state.languages.filter { matches($0.language) }
    let available = state.available.filter { matches($0) }
    LazyVStack(alignment: .leading, spacing: AppLayout.gridGap) {
      AppSearchField(query: $query, placeholder: TranslationCopy.FindLanguage)
      heading("On this device", local.count)
      ForEach(local, id: \.language.tag) { row in
        HStack {
          language(row.language)
          if row.trailing == .spinner { AppButtonSpinner() }
          else {
            HStack(spacing: AppLayout.smallGap) {
              AppIcon(.Check, size: AppLayout.smallIcon)
              Text("Installed").loopText(LoopType.caption)
            }.foregroundStyle(colors.positive)
          }
        }
        AppDivider()
      }
      Text(TranslationSettingsState.removalCaption).loopText(LoopType.caption).foregroundStyle(colors.muted)
      if !available.isEmpty {
        heading("Available to download", available.count)
        ForEach(available, id: \.tag) { item in
          HStack {
            language(item)
            AppTextButton(action: { state.add(item.tag) }) {
              HStack(spacing: AppLayout.smallGap) {
                AppIcon(.Download, size: AppLayout.smallIcon)
                Text(state.failed.contains(item.tag) ? "Retry" : "Download")
              }
            }
          }
          AppDivider()
        }
      }
    }.padding(AppLayout.inset)
  }

  private func matches(_ item: TranslationLanguage) -> Bool {
    query.isEmpty || item.name.localizedCaseInsensitiveContains(query) ||
      nativeName(item).localizedCaseInsensitiveContains(query)
  }

  private func nativeName(_ item: TranslationLanguage) -> String {
    TranslationLanguages.displayName(item.tag, inLocale: Locale(identifier: item.tag))
  }

  private func heading(_ title: String, _ count: Int) -> some View {
    HStack {
      Text(title).loopText(LoopType.section)
      Spacer()
      Text(String(count)).loopText(LoopType.action)
    }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
  }

  private func language(_ item: TranslationLanguage) -> some View {
    let native = nativeName(item)
    return VStack(alignment: .leading, spacing: AppLayout.smallGap) {
      Text(item.name).loopText(LoopType.openingTitle)
      if native != item.name {
        Text(native).loopText(LoopType.caption).foregroundStyle(colors.muted)
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
