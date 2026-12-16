import SwiftUI
import YabaiUI

extension EnvironmentValues {
  @Entry var readingShelfToggle: Binding<Bool>? = nil
}

struct ReadingHeader {
  let bounds: Anchor<CGRect>
  let cover: AppCoverSwatches?
}

struct ReadingHeaderKey: PreferenceKey {
  static var defaultValue: ReadingHeader? { nil }
  static func reduce(value: inout ReadingHeader?, nextValue: () -> ReadingHeader?) {
    value = nextValue() ?? value
  }
}

struct ReadingAction: ViewModifier {
  func body(content: Content) -> some View {
    content.frame(width: AppLayout.iconTouchSize, height: AppLayout.iconTouchSize)
      .modifier(LoopReadingControl())
  }
}

/// Resolve the card bounds outside the scroll clip so a single field spans the status area,
/// controls and book. The artwork leaves with the book while the controls remain reachable.
struct ReadingHeaderBar<Controls: View>: ViewModifier {
  @Environment(\.loopColors) private var colors
  let selecting: Bool
  @ViewBuilder let controls: () -> Controls
  @State private var overCard = false
  @State private var barHeight: CGFloat = .zero

  func body(content: Content) -> some View {
    let bright = overCard && !selecting && !colors.highContrast
    VStack(spacing: .zero) {
      HStack(spacing: AppLayout.headingGap) { controls() }
        .environment(\.loopOverReadingArt, bright)
        .appContentColor(bright ? LoopLight.ink : colors.onBackground)
        .padding(.horizontal, AppLayout.gutter)
        .padding(.vertical, AppLayout.headingGap)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
      // A full-height safe-area overlay lets the moving resume button intercept
      // toolbar taps. Keep distinct hit regions and feather only the leading edge.
      content.mask(alignment: .top) {
        GeometryReader { proxy in
          LinearGradient(colors: [.clear, colors.onBackground],
                         startPoint: .top, endPoint: .init(x: 0.5,
                           y: AppLayout.gutter / max(1, proxy.size.height + proxy.safeAreaInsets.bottom)))
            // Continue the mask under the native tab bar, including its safe area.
            .padding(.bottom, -proxy.safeAreaInsets.bottom)
        }
      }
    }
    #if os(iOS)
    .toolbar(.hidden, for: .navigationBar)
    #endif
    .backgroundPreferenceValue(ReadingHeaderKey.self) { header in
      GeometryReader { proxy in
        let remaining = header.map { proxy[$0.bounds].maxY - barHeight } ?? 0
        let fade = min(1, max(0, remaining / LoopReadingLayout.headerRadius))
        ZStack(alignment: .top) {
          colors.background
          if let header, remaining > 0, !selecting {
            let top = proxy.safeAreaInsets.top
            LoopAmbientField(cover: header.cover)
              .frame(height: top + barHeight + remaining)
              .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: LoopReadingLayout.headerRadius,
                                                bottomTrailingRadius: LoopReadingLayout.headerRadius))
              .offset(y: -top)
              .opacity(fade)
          }
        }
        .onChange(of: fade >= 0.6, initial: true) { overCard = $1 }
      }
    }
  }
}
