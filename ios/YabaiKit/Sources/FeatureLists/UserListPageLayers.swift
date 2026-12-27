import FeatureLibrary
import SwiftUI
import YabaiUI

#if DEBUG
@MainActor final class ListPageBodyProbe {
  private(set) var evaluations = 0
  private(set) var gridEvaluations = 0
  func recordGrid() { gridEvaluations += 1 }
  func record() { evaluations += 1 }
}

extension EnvironmentValues {
  @Entry var listPageBody: ListPageBodyProbe?
}
#endif

/// The header and the sheet are siblings in one scroll view. Only the header
/// compensates for scrolling, so the grid keeps native scrolling and pinning.
struct UserListPageLayers<Header: View, Sheet: View>: View {
  let tones: LoopCoverTones?
  let onScrolledChanged: (Bool) -> Void
  let bar: (_ showName: Bool, _ overArt: Bool) -> UserListBar
  @ViewBuilder let header: (@escaping (Bool) -> Void) -> Header
  @ViewBuilder let sheet: (CGFloat, CGFloat) -> Sheet
  @Environment(\.loopColors) private var colors
  @Environment(\.loopRailVisible) private var railed
  @Environment(\.listPageInsets) private var insets
  @Environment(\.listPagePlaces) private var places
  @Environment(\.listFlight) private var flight
  @State private var title = ListTitleVisibility()
  @State private var headerHeight: CGFloat = 0

  private var empty: Bool { tones == nil }
  private var overArt: Bool { !empty && !colors.highContrast }
  private var edge: UnevenRoundedRectangle {
    let radius = DesignTokens.Radius.radiusSheet
    return UnevenRoundedRectangle(topLeadingRadius: radius, topTrailingRadius: radius)
  }

  var body: some View {
    VStack(spacing: .zero) {
      FixedListBar(title: title, overArt: overArt, bar: bar)
        .modifier(FlightPart(.rest))
        .padding(.top, insets.top)
        .zIndex(1)
      GeometryReader { proxy in
        ScrollView {
          content(width: proxy.size.width, viewport: proxy.size.height)
        }
        .clipShape(edge)
      }
    }
    .padding(.leading, insets.leading).padding(.trailing, insets.trailing)
    .background(alignment: .top) {
      if let tones, overArt {
        let belowClock = railed ? insets.top : .zero
        let height = insets.top - belowClock + LoopListPageStyle.barHeight + headerHeight + DesignTokens.Radius.radiusSheet
        tones.night.color.overlay(alignment: .top) {
          LoopCoverField(tones: tones).frame(height: height).modifier(FlightPart(.field(height: height, top: belowClock)))
        }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: railed ? DesignTokens.Radius.radiusSheet : .zero))
        .padding(.top, belowClock)
        .background(colors.background)
      } else {
        (colors.highContrast ? colors.background : colors.raised).ignoresSafeArea()
      }
    }
    .onAppear { places?.pane = nil; places?.scrolled = title.covered }
    .onChange(of: overArt && !railed, initial: true) { _, value in
      if flight?.colorAtTop != value { flight?.colorAtTop = value }
    }
  }

  func content(width: CGFloat, viewport: CGFloat) -> some View {
    let room = max(.zero, viewport - insets.bottom - AppLayout.contentBottom)
    return VStack(spacing: .zero) {
      header { title.aboveBar = $0 }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
        .modifier(BehindSheet(room: room, empty: empty) { gone in
          title.covered = gone
          places?.scrolled = gone
          onScrolledChanged(gone)
        })
      sheet(width, empty ? max(.zero, viewport - headerHeight) : viewport)
        .modifier(FlightPart(.rest))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
          // Continue the paper through bottom bounce, without adding scroll range.
          edge.fill(colors.background).padding(.bottom, -viewport)
            .overlay(alignment: .top) {
              edge.strokeBorder(colors.hair, lineWidth: AppLayout.hairline)
                .padding([.horizontal, .bottom], -AppLayout.hairline).clipped()
            }
        }
        .modifier(FlightSheet())
    }.appDynamicType()
  }
}

@MainActor @Observable private final class ListTitleVisibility {
  var aboveBar = false
  var covered = false
}

private struct FixedListBar: View {
  let title: ListTitleVisibility
  let overArt: Bool
  let bar: (Bool, Bool) -> UserListBar
  var body: some View { bar(title.aboveBar || title.covered, overArt) }
}

/// Measure the unshifted row. Moving its contents keeps buttons in the scroll
/// view, including when a drag starts on the last action of a tall header.
private struct BehindSheet: ViewModifier {
  let room: CGFloat
  let empty: Bool
  let crossing: (Bool) -> Void
  @State private var gone = false

  func body(content: Content) -> some View {
    let room = room, empty = empty
    content
      // Placed while drawing: through state the header would trail the finger by a frame and shake.
      .visualEffect { header, proxy in
        let pose = behindSheetPose(proxy, room: room, empty: empty)
        return header.offset(y: pose.translation).opacity(Double(pose.alpha))
      }
      .clipped()
      .contentShape(Rectangle())
      .allowsHitTesting(!gone)
      .accessibilityHidden(gone)
      .onGeometryChange(for: Bool.self) { behindSheetPose($0, room: room, empty: empty).alpha == 0 } action: { value in
        gone = value
        crossing(value)
      }
  }
}

private nonisolated func behindSheetPose(_ proxy: GeometryProxy, room: CGFloat, empty: Bool) -> ListHeaderPose {
  let frame = proxy.frame(in: .scrollView(axis: .vertical))
  if empty { return ListHeaderPose(remaining: max(0, frame.maxY), translation: 0, alpha: frame.maxY > 0 ? 1 : 0) }
  return listHeaderPose(height: frame.height, room: room, scroll: -frame.minY)
}

/// A single drawing, with the same flexible column widths as the book grid.
struct ListEmptyPlaces: View {
  let columns: Int
  @Environment(\.loopColors) private var colors

  var body: some View {
    let hair = colors.hair
    Canvas { context, size in
      let gap = AppLayout.gridGap
      let width = (size.width + gap) / CGFloat(columns) - gap
      guard width > 0, size.height > 0 else { return }
      let height = width / CGFloat(LibraryCoverAspectRatio)
      let fade = GraphicsContext.Shading.linearGradient(Gradient(colors: [hair, hair.opacity(0)]),
        startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height))
      var path = Path()
      var y: CGFloat = .zero
      while y < size.height {
        for column in 0..<columns {
          let rect = CGRect(x: CGFloat(column) * (width + gap), y: y, width: width, height: height)
          path.addPath(AppCoverShape().path(in: rect))
        }
        y += height + gap
      }
      context.stroke(path, with: fade, lineWidth: AppLayout.hairline)
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}
