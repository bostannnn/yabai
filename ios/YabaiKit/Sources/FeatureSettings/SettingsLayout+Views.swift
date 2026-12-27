import SwiftUI
import YabaiUI

@MainActor @Observable public final class SettingsScreenState {
  private var offsets: [SettingsPage?: Bool] = [:]
  private var lastReport: Bool?
  public init() {}

  func scrolled(_ page: SettingsPage?) -> Bool { offsets[page] ?? false }
  func scroll(_ value: Bool, for page: SettingsPage?) { offsets[page] = value }
  func report(_ page: SettingsPage?, to callback: (Bool) -> Void) {
    let value = scrolled(page)
    guard value != lastReport else { return }
    lastReport = value
    callback(value)
  }
  func remove(_ page: SettingsPage?) { offsets.removeValue(forKey: page) }
}

struct SettingsPageContainer<Content: View>: View {
  let page: SettingsPage?
  let state: SettingsScreenState
  let contentTopInset: CGFloat
  @ViewBuilder let content: () -> Content

  var body: some View {
    AppScreenHost {
      VStack(alignment: .leading, spacing: AppLayout.sectionGap) { content() }
        .frame(maxWidth: AppLayout.centreMaxWidth, alignment: .leading)
        .frame(maxWidth: .infinity)
        .padding(.top, contentTopInset)
    }
    .appDynamicType()
    .onScrollGeometryChange(for: Bool.self) {
      $0.contentOffset.y + $0.contentInsets.top > 0
    } action: { _, value in
      state.scroll(value, for: page)
    }
    .modifier(SettingsBar(title: page?.title))
  }
}

/// An opened page's name stands beside Back; the hub has its own title on the page.
private struct SettingsBar: ViewModifier {
  let title: String?
  func body(content: Content) -> some View {
    if let title { content.appPageBar(title: title) } else { content.appTopBar(surfaceVisible: true) }
  }
}

struct SettingsPageLine: View {
  @Environment(\.appTheme) private var theme
  let text: String
  let error: Bool
  let style: AppTextStyle
  init(
    _ text: String, error: Bool = false, style: AppTextStyle = DesignTokens.Typography.bodyMedium
  ) {
    self.text = text
    self.error = error
    self.style = style
  }
  var body: some View {
    Text(text).appTextStyle(style)
      .foregroundStyle(theme.colors[error ? .error : .onSurfaceVariant].color)
      .fixedSize(horizontal: false, vertical: true)
  }
}
