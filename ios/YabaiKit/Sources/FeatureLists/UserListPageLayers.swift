import SwiftUI
import YabaiUI

/// The one-scroll version. Only the two crossings affect the fixed bar.
struct UserListPageLayers<Header: View, Sheet: View>: View {
  let tones: LoopCoverTones?
  let onScrolledChanged: (Bool) -> Void
  let bar: (_ showName: Bool, _ overArt: Bool) -> UserListBar
  @ViewBuilder let header: (@escaping (Bool) -> Void) -> Header
  @ViewBuilder let sheet: (CGFloat) -> Sheet
  @Environment(\.loopColors) private var colors
  @State private var nameHidden = false
  @State private var sheetAtBar = false

  var body: some View {
    let deep = colors.highContrast ? nil : tones?.deep.color
    let background = deep ?? colors.background
    VStack(spacing: .zero) {
      bar(nameHidden, deep != nil && !sheetAtBar)
        .background((sheetAtBar ? colors.background : background).ignoresSafeArea())
        .zIndex(1)
      GeometryReader { proxy in
        ScrollView {
          content(width: proxy.size.width, viewport: proxy.size.height)
        }
        .scrollClipDisabled()
        .onScrollGeometryChange(for: Bool.self) {
          $0.contentOffset.y + $0.contentInsets.top > 0
        } action: { _, value in onScrolledChanged(value) }
      }
    }
    .background(background.ignoresSafeArea())
  }

  func content(width: CGFloat, viewport: CGFloat) -> some View {
    VStack(spacing: .zero) {
      header { nameHidden = $0 }
        .onGeometryChange(for: Bool.self) {
          $0.frame(in: .scrollView(axis: .vertical)).maxY <= 0
        } action: { sheetAtBar = $0 }
      sheet(width)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
          // Carry a short sheet to the bottom without adding empty scroll range.
          UnevenRoundedRectangle(topLeadingRadius: DesignTokens.Radius.radiusSheet,
                                 topTrailingRadius: DesignTokens.Radius.radiusSheet)
            .fill(colors.background).padding(.bottom, -viewport).ignoresSafeArea(edges: .horizontal)
        }
    }.appDynamicType()
  }
}
