import SwiftUI
import YabaiUI

public struct LibraryReadStatusBadge: View {
  @Environment(\.appTheme) private var theme
  public init() {}
  public var body: some View {
    AppCoverBadge(color: .primary, round: true) {
      AppIcon(.Check, size: AppLayout.sheetLabelTop).foregroundStyle(theme.colors[.onPrimary].color)
        .frame(width: AppLayout.roundCheckSize, height: AppLayout.roundCheckSize)
    }.accessibilityLabel("Read")
  }
}
