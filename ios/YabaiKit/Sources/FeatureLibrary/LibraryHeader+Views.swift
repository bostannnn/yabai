import SwiftUI
import YabaiUI

public struct LibraryHeaderBlock: View {
  @Environment(\.appTheme) private var theme
  let header: LibraryHeader
  let onTitleHeightChanged: (CGFloat) -> Void
  public init(header: LibraryHeader, onTitleHeightChanged: @escaping (CGFloat) -> Void = { _ in }) {
    self.header = header; self.onTitleHeightChanged = onTitleHeightChanged
  }
  public var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      Text(header.title).appTextStyle(AppTypography.displayTitle).accessibilityAddTraits(.isHeader)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onTitleHeightChanged($0) }
      if header.hasSummaryLine {
        Text(header.summary ?? "\u{00a0}").appTextStyle(
          DesignTokens.Typography.bodyMedium.adjusted(size: 14, weight: 500)
        )
        .foregroundStyle(theme.colors[.onSurfaceVariant].color).lineLimit(1)
      }
    }.frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(
      theme.colors[.onSurface].color)
  }
}
