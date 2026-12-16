import CoreModel
import SwiftUI
import YabaiUI

public enum ReaderChromeDefaults {
  public static let barHeight = AppLayout.barHeight
  public static let buttonSize: CGFloat = 42
  public static let titleClearance = buttonSize * 2
  public static let inset = AppLayout.controlInset
  public static let compactInset = AppLayout.headingGap
  public static let cornerRadius: CGFloat = 28
  public static let panelGap = AppLayout.actionGap
  public static let sheetHeightFraction: CGFloat = 0.7
  public static let contentsWidth: CGFloat = 360
  public static let pagesWidth: CGFloat = 380
  public static let settingsWidth = AppLayout.sheetWidth
  public static let barHorizontalInset: CGFloat = 7
  public static let titleGap: CGFloat = 1
  public static let dockStart: CGFloat = 9
  public static let dockEnd: CGFloat = 18
  public static let noGap: CGFloat = 0
  public static let titleStyle = DesignTokens.Typography.labelMedium.adjusted(
    size: 15, lineHeight: 24, weight: 800)
  public static let subtitleStyle = DesignTokens.Typography.labelMedium.adjusted(
    size: 12, lineHeight: 16, weight: 600)
  public static func stripThumbnailHeight(screenWidthDp: Int, screenHeightDp: Int) -> CGFloat {
    screenWidthDp < 600 ? 70 : screenWidthDp > screenHeightDp ? 96 : 110
  }
}
public struct ReaderTopBar<Actions: View>: View {
  let title: String
  let subtitle: String?
  let titleIdentifier: String
  let onBack: () -> Void
  let actions: Actions
  @ScaledMetric private var textScale: CGFloat = 1
  @Environment(\.appTheme) private var theme
  public init(
    title: String, subtitle: String? = nil, titleIdentifier: String = "reader-title", onBack: @escaping () -> Void,
    @ViewBuilder actions: () -> Actions = { EmptyView() }
  ) {
    self.title = title
    self.subtitle = subtitle
    self.titleIdentifier = titleIdentifier
    self.onBack = onBack
    self.actions = actions()
  }
  public var body: some View {
    let tokens = readerOverlayTokens(theme: theme)
    ZStack {
      HStack(spacing: ReaderChromeDefaults.noGap) {
        ReaderBarButton(.back, onClick: onBack)
        Spacer()
        actions
      }
      let detail = subtitle.flatMap { nonblank($0) }
      VStack(spacing: ReaderChromeDefaults.titleGap) {
        let detailHeight = detail == nil ? 0 : ReaderChromeDefaults.subtitleStyle.lineHeight + ReaderChromeDefaults.titleGap
        let available = ReaderChromeDefaults.barHeight - detailHeight
        let scale = min(textScale, available / ReaderChromeDefaults.titleStyle.lineHeight)
        let style = LoopType.scaled(ReaderChromeDefaults.titleStyle, by: scale)
        let lines = detail == nil && style.lineHeight * 2 <= ReaderChromeDefaults.barHeight ? 2 : 1
        AppAutoSizedText(title, styles: [style, LoopType.scaled(style, by: 0.9)],
          maxLines: lines, centered: true)
          .foregroundStyle(tokens.colors.primaryText.color)
        if let detail {
          Text(detail).appTextStyle(ReaderChromeDefaults.subtitleStyle).lineLimit(1)
            .foregroundStyle(tokens.colors.secondaryText.color)
        }
      }.multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Give the heading the whole slot and read both unabridged strings,
        // including when a long title has to use the smaller visual style.
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, detail].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(.isHeader)
        .padding(.horizontal, ReaderChromeDefaults.titleClearance).allowsHitTesting(false)
        .accessibilityIdentifier(titleIdentifier)
    }.padding(.horizontal, ReaderChromeDefaults.barHorizontalInset).frame(
      height: ReaderChromeDefaults.barHeight
    )
    .readerChromeSurface()
  }
}
public struct ReaderDock<Strip: View, Row: View>: View {
  let strip: Strip
  let row: Row
  public init(@ViewBuilder strip: () -> Strip = { EmptyView() }, @ViewBuilder row: () -> Row) {
    self.strip = strip()
    self.row = row()
  }
  public var body: some View {
    VStack(spacing: ReaderChromeDefaults.noGap) {
      if Strip.self != EmptyView.self { strip.padding(.top, ReaderChromeDefaults.panelGap) }
      HStack(spacing: AppLayout.controlInset) { row }
        .padding(.leading, ReaderChromeDefaults.dockStart).padding(
          .trailing, ReaderChromeDefaults.dockEnd
        )
        .frame(height: ReaderDockDefaults.rowHeight)
    }.readerChromeSurface()
  }
}
public struct ReaderBarControl: Sendable {
  let icon: AppIcons
  let label: String
  let identifier: String

  public static let back = Self(icon: .ArrowBack, label: "Back to library", identifier: "reader-back")
  public static let preferences = Self(icon: .FormatSize, label: "Reader preferences", identifier: "reader-settings")
  public static let settings = Self(icon: .Tune, label: "Reading settings", identifier: "reader-settings")
  public static let contents = Self(icon: .Toc, label: "Table of contents", identifier: "reader-contents")
  public static let pages = Self(icon: .GridView, label: "Pages", identifier: "reader-pages")
  public static let previous = Self(icon: .NavigateBefore, label: "Previous page", identifier: "reader-previous-page")
  public static let next = Self(icon: .NavigateNext, label: "Next page", identifier: "reader-next-page")
}
public struct ReaderBarButton: View {
  @Environment(\.loopColors) private var colors
  let control: ReaderBarControl
  let onClick: () -> Void
  let active: Bool
  let enabled: Bool
  @Environment(\.appTheme) private var theme
  public init(
    _ control: ReaderBarControl, onClick: @escaping () -> Void, active: Bool = false,
    enabled: Bool = true
  ) {
    self.control = control
    self.onClick = onClick
    self.active = active
    self.enabled = enabled
  }
  public var body: some View {
    let tokens = readerOverlayTokens(theme: theme)
    Group {
      if control.icon == .FormatSize {
        AppCoverButton(control.label, action: onClick) {
          Text("Aa").loopText(LoopType.openingTitle).lineLimit(1).minimumScaleFactor(0.7)
            .foregroundStyle(active ? colors.onAction : tokens.colors.accent.color)
            .frame(width: ReaderChromeDefaults.buttonSize, height: ReaderChromeDefaults.buttonSize)
            .background { if active { Circle().fill(colors.action) } }
        }.disabled(!enabled)
      } else {
        AppIconButton(
          control.icon, label: control.label, enabled: enabled, size: ReaderChromeDefaults.buttonSize,
          containerColor: active ? colors.action : nil,
          contentColor: active
            ? colors.onAction : tokens.colors.primaryText.color, action: onClick
        )
      }
    }
    .accessibilityIdentifier(control.identifier)
    .accessibilityAddTraits(active ? .isSelected : [])
  }
}
public struct ReaderPanelSlot: Equatable, Sendable {
  public let sheetMaxHeight: CGFloat
  public let topBarInset: CGFloat
  public let windowHeight: CGFloat?
  public init(sheetMaxHeight: CGFloat, topBarInset: CGFloat = 0, windowHeight: CGFloat? = nil) {
    self.sheetMaxHeight = sheetMaxHeight
    self.topBarInset = topBarInset
    self.windowHeight = windowHeight
  }
}
public struct ReaderFrameInsets: Hashable, Sendable {
  public let top: CGFloat
  public let bottom: CGFloat
  public let leading: CGFloat
  public let trailing: CGFloat
  public init(top: CGFloat = 0, bottom: CGFloat = 0, leading: CGFloat = 0, trailing: CGFloat = 0) {
    self.top = top
    self.bottom = bottom
    self.leading = leading
    self.trailing = trailing
  }
}
public struct ReaderChromeGeometry: Equatable, Sendable {
  public let topBar: CGRect
  public let dock: CGRect
  public let safeFrame: CGRect
  public let dockVisible: Bool
  public let dockReach: CGFloat
  public let slot: ReaderPanelSlot
}
public func readerChromeGeometry(
  window: CGSize, safeArea: ReaderFrameInsets, dockHeight: CGFloat, panelOpen: Bool
) -> ReaderChromeGeometry {
  let inset = ReaderChromeDefaults.compactInset
  let safe = CGRect(
    x: safeArea.leading, y: safeArea.top,
    width: max(0, window.width - safeArea.leading - safeArea.trailing),
    height: max(0, window.height - safeArea.top - safeArea.bottom))
  let width = max(0, safe.width - inset * 2)
  let top = CGRect(
    x: safe.minX + inset, y: safe.minY + inset, width: width, height: ReaderChromeDefaults.barHeight
  )
  let dock = CGRect(
    x: safe.minX + inset, y: safe.maxY - inset - dockHeight, width: width, height: dockHeight)
  return .init(
    topBar: top, dock: dock, safeFrame: safe, dockVisible: !panelOpen,
    dockReach: panelOpen ? 0 : max(0, window.height - dock.minY),
    slot: .init(
      sheetMaxHeight: window.height * ReaderChromeDefaults.sheetHeightFraction,
      topBarInset: top.maxY - safe.minY + ReaderChromeDefaults.panelGap, windowHeight: window.height
    ))
}
public struct ReaderChromeFrame<TopBar: View, Dock: View, Panels: View>: View {
  let panelOpen: Bool
  let onDismissPanel: () -> Void
  let topBar: TopBar
  let dock: Dock
  let panels: (ReaderPanelSlot) -> Panels
  @State private var dockHeight = ReaderDockDefaults.rowHeight
  @Environment(\.readerDockReach) private var dockReach
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  public init(
    panelOpen: Bool, onDismissPanel: @escaping () -> Void,
    @ViewBuilder topBar: () -> TopBar, @ViewBuilder dock: () -> Dock,
    @ViewBuilder panels: @escaping (ReaderPanelSlot) -> Panels
  ) {
    self.panelOpen = panelOpen
    self.onDismissPanel = onDismissPanel
    self.topBar = topBar()
    self.dock = dock()
    self.panels = panels
  }
  public var body: some View {
    GeometryReader { safeProxy in
      let insets = safeProxy.safeAreaInsets
      let window = CGSize(
        width: safeProxy.size.width + insets.leading + insets.trailing,
        height: safeProxy.size.height + insets.top + insets.bottom)
      let geometry = readerChromeGeometry(
        window: window,
        safeArea: .init(
          top: insets.top, bottom: insets.bottom, leading: insets.leading, trailing: insets.trailing
        ), dockHeight: dockHeight, panelOpen: panelOpen)
      ZStack(alignment: .top) {
        AppFloatingPanelScrim(visible: panelOpen, onDismissRequest: onDismissPanel)
        // A group spanning both bars can retain its portrait accessibility bounds
        // after rotation, leaving the trailing action outside its parent. Refresh
        // just that group when its width changes. Panels and the page keep their state.
        ZStack(alignment: .top) {
          // A modal panel owns dismissal. Keep Back and preferences out of
          // the focus order and the hit-test tree until it closes.
          if !panelOpen {
            topBar.padding(.horizontal, ReaderChromeDefaults.compactInset).padding(
              .top, ReaderChromeDefaults.compactInset)
          }
          VStack(spacing: ReaderChromeDefaults.noGap) {
            Spacer()
            if geometry.dockVisible {
              dock.onGeometryChange(for: CGFloat.self) {
                $0.size.height
              } action: {
                dockHeight = $0
              }
              .padding(.horizontal, ReaderChromeDefaults.compactInset).padding(
                .bottom, ReaderChromeDefaults.compactInset
              )
              .transition(.move(edge: .bottom).combined(with: .opacity))
            }
          }
        }
        .frame(width: safeProxy.size.width, height: safeProxy.size.height)
        .accessibilityElement(children: .contain)
        .accessibilityHidden(panelOpen)
        .allowsHitTesting(!panelOpen)
        .id(geometry.topBar.width)
        panels(geometry.slot)
      }.onChange(of: geometry.dockReach, initial: true) { _, value in dockReach?.value = value }
        .animation(reduceMotion ? nil : AppMotion.spatial, value: panelOpen)
    }.onDisappear { dockReach?.value = 0 }
  }
}
public struct ReaderPanel<Content: View>: View {
  @Environment(\.readerGlassEnabled) private var glass
  let visible: Bool
  let placement: AppFloatingPanelPlacement
  let slot: ReaderPanelSlot
  let title: String?
  let onDismissRequest: () -> Void
  let testTag: String?
  let content: Content
  @Environment(\.appTheme) private var theme
  public init(
    visible: Bool, placement: AppFloatingPanelPlacement, width: CGFloat, slot: ReaderPanelSlot,
    title: String? = nil, onDismissRequest: @escaping () -> Void, testTag: String? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.visible = visible
    self.placement = placement
    self.slot = slot
    self.title = title
    self.onDismissRequest = onDismissRequest
    self.testTag = testTag
    self.content = content()
    // Width is retained for source compatibility; the phone resolver chooses full / 360.
  }
  public var body: some View {
    GeometryReader { proxy in
      AppFloatingPanel(
        visible: visible, placement: placement, title: title, onDismissRequest: onDismissRequest,
        topBarInset: slot.topBarInset,
        maxHeight: proxy.size.width > proxy.size.height ? nil : slot.sheetMaxHeight,
        glass: glass,
        containerColor: readerOverlayTokens(theme: theme).containerToken,
        windowHeight: slot.windowHeight, showsScrim: false,
        testTag: testTag
      ) { content }
    }
  }
}
private struct ReaderChromeSurface: ViewModifier {
  @Environment(\.appTheme) private var theme
  @Environment(\.readerGlassEnabled) private var glass
  func body(content: Content) -> some View {
    let tokens = readerOverlayTokens(theme: theme)
    let shape = RoundedRectangle(cornerRadius: ReaderChromeDefaults.cornerRadius)
    if glass {
      content.appGlass(in: shape, container: tokens.containerToken)
    } else {
      content.background(tokens.colors.container.color, in: shape)
    }
  }
}
extension View {
  fileprivate func readerChromeSurface() -> some View { modifier(ReaderChromeSurface()).accessibilityElement(children: .contain) }
}
