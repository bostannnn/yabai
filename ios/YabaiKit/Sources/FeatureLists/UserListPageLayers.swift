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
  @Environment(\.listPageInsets) private var insets
  @Environment(\.listPagePlaces) private var places
  @Environment(\.listFlight) private var flight
  @State private var nameHidden = false
  @State private var sheetAtBar = false
  // The folder's ground runs behind the bar and the header, down to the sheet.
  @State private var headerHeight: CGFloat = 0

  var body: some View {
    let tones = colors.highContrast ? nil : tones
    VStack(spacing: .zero) {
      bar(nameHidden, tones != nil && !sheetAtBar)
        .modifier(FlightPart(.rest))
        .padding(.top, insets.top)
        .background { if sheetAtBar { colors.background.ignoresSafeArea() } }
        .zIndex(1)
      GeometryReader { proxy in
        ScrollView {
          content(width: proxy.size.width, viewport: proxy.size.height)
        }
        .scrollClipDisabled()
        .clipShape(BelowBar())
        .onScrollGeometryChange(for: Bool.self) {
          $0.contentOffset.y + $0.contentInsets.top > 0
        } action: { _, value in
          places?.scrolled = value
          onScrolledChanged(value)
        }
      }
    }
    .padding(.leading, insets.leading).padding(.trailing, insets.trailing)
    .padding(.bottom, insets.bottom)
    .onChange(of: tones != nil && !sheetAtBar, initial: true) { _, value in flight?.colorAtTop = value }
    .background(alignment: .top) {
      if let tones {
        // Pulled past its end, the page shows the colour the field ends in.
        tones.night.color.overlay(alignment: .top) {
          let height = insets.top + LoopListPageStyle.barHeight + headerHeight + DesignTokens.Radius.radiusSheet
          LoopCoverField(tones: tones).frame(height: height).modifier(FlightPart(.field(height: height)))
        }.ignoresSafeArea()
      } else {
        colors.background.ignoresSafeArea()
      }
    }
  }

  func content(width: CGFloat, viewport: CGFloat) -> some View {
    VStack(spacing: .zero) {
      header { nameHidden = $0 }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
        .onGeometryChange(for: Bool.self) {
          $0.frame(in: .scrollView(axis: .vertical)).maxY <= 0
        } action: { sheetAtBar = $0 }
      sheet(width)
        .modifier(FlightPart(.rest))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
          // Carry a short sheet to the bottom without adding empty scroll range.
          UnevenRoundedRectangle(topLeadingRadius: DesignTokens.Radius.radiusSheet,
                                 topTrailingRadius: DesignTokens.Radius.radiusSheet)
            .fill(colors.background).padding(.bottom, -viewport).ignoresSafeArea(edges: .horizontal)
        }
        .modifier(FlightSheet())
    }.appDynamicType()
  }
}

/// The words scroll away under the bar, which has no ground of its own over the field. The other sides stay open.
private struct BelowBar: Shape {
  func path(in rect: CGRect) -> Path {
    Path(CGRect(x: rect.minX - rect.width, y: rect.minY, width: rect.width * 3, height: rect.height * 2))
  }
}
