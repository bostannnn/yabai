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
      LanguageHeading(title: TranslationCopy.OnThisTablet, count: local.count)
      ForEach(local, id: \.language.tag) { row in
        HStack {
          LanguageNames(name: row.language.name, native: row.language.nativeName)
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
        LanguageHeading(title: TranslationCopy.AvailableToDownload, count: available.count)
        ForEach(available, id: \.tag) { item in
          HStack {
            LanguageNames(name: item.name, native: item.nativeName)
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
      item.nativeName.localizedCaseInsensitiveContains(query)
  }
}

extension TranslationLanguage {
  var nativeName: String {
    TranslationLanguages.displayName(tag, inLocale: Locale(identifier: tag))
  }
}

struct LanguageHeading: View {
  let title: String
  let count: Int

  var body: some View {
    HStack {
      Text(title).loopText(LoopType.section)
      Spacer()
      Text(String(count)).loopText(LoopType.action)
    }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
  }
}

struct LanguageNames: View {
  let name: String
  var native: String?
  var selected = false
  @Environment(\.loopColors) private var colors

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.smallGap) {
      Text(name).loopText(LoopType.openingTitle)
        .foregroundStyle(selected ? colors.action : colors.onBackground)
      if let native, native != name {
        Text(native).loopText(LoopType.caption).foregroundStyle(colors.muted)
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
