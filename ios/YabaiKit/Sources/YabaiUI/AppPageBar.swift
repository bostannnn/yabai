import SwiftUI

/// How large an opened page's name stands beside Back: a page of its own, or a step in a flow.
public enum AppPageBarSize: Sendable {
  case page, step

  /// Largest first. The name shrinks before it is cut. Its line is tall enough for the tails of "g" and "y", which
  /// the measured text would otherwise clip.
  var styles: [AppTextStyle] {
    let sizes: [CGFloat] = self == .page ? [28, 25, 22, 20, 17] : [20, 17]
    return sizes.map { AppMaterialTypography.headlineMedium.adjusted(size: $0, lineHeight: ($0 * 1.4).rounded(.up)) }
  }
}

/// The bar of an opened page: Back in its circle, then the page's name beside it, leading (project/titles.md).
/// The name stays the system's title too, for the Back menu of the page above it and for VoiceOver.
private struct AppPageBar<Leading: View>: ViewModifier {
  @Environment(\.appTheme) private var theme
  @State private var width: CGFloat = 0
  let title: String
  let size: AppPageBarSize
  let leading: Leading

  /// What Back leaves of the bar: its circle, the gap after it and the bar's own insets.
  private var room: CGFloat {
    max(0, width - 2 * AppLayout.gutter - AppLayout.iconTouchSize - 2 * AppLayout.controlInset)
  }

  func body(content: Content) -> some View {
    #if os(iOS)
      content
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .toolbar(removing: .title)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .toolbar {
          ToolbarItemGroup(placement: .topBarLeading) { leading }
          if room > 0 {
            ToolbarSpacer(.fixed, placement: .topBarLeading)
            ToolbarItem(placement: .topBarLeading) {
              AppPageBarTitle(title: title, size: size).frame(width: room, alignment: .leading)
            }.sharedBackgroundVisibility(.hidden)
          }
        }
        .toolbarBackground(theme.colors[.background].color, for: .navigationBar)
    #else
      content.navigationTitle(title).toolbar {
        ToolbarItemGroup(placement: .navigation) { leading }
      }
    #endif
  }
}

struct AppPageBarTitle: View {
  @Environment(\.loopColors) private var colors
  let title: String
  let size: AppPageBarSize

  var body: some View {
    AppAutoSizedText(title, styles: size.styles, maxLines: 1)
      .foregroundStyle(colors.onBackground)
      // The sizes it measures lie outside the bar and would stretch what VoiceOver outlines.
      .contentShape(.accessibility, Rectangle())
      .accessibilityAddTraits(.isHeader)
  }
}

public extension View {
  func appPageBar<Leading: View>(
    title: String, size: AppPageBarSize = .page, @ViewBuilder leading: () -> Leading = { EmptyView() }
  ) -> some View {
    modifier(AppPageBar(title: title, size: size, leading: leading()))
  }
}
