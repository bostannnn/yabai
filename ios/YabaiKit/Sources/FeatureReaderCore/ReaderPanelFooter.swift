import SwiftUI
import YabaiUI

public struct ReaderPanelFooter<Below: View>: View {
  let position: String
  let percent: String
  let below: Below
  @Environment(\.appTheme) private var theme
  public init(position: String, percent: String, @ViewBuilder below: () -> Below = { EmptyView() })
  {
    self.position = position
    self.percent = percent
    self.below = below()
  }
  public var body: some View {
    let c = readerOverlayTokens(theme: theme).colors
    VStack(spacing: ReaderChromeDefaults.noGap) {
      AppDivider()
      VStack(spacing: AppLayout.headingGap) {
        HStack {
          Text(position).foregroundStyle(c.secondaryText.color).frame(
            maxWidth: .infinity, alignment: .leading)
          Text(percent).fontWeight(.semibold).monospacedDigit().foregroundStyle(c.primaryText.color)
        }.appTextStyle(DesignTokens.Typography.button).lineLimit(1)
        below
      }.padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.sheetLabelTop)
    }
  }
}
