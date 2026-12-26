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
  public static let settingsWidth = AppLayout.sheetWidth
  public static let barHorizontalInset: CGFloat = 7
  public static let titleGap: CGFloat = 1
  public static let noGap: CGFloat = 0
  public static let titleStyle = DesignTokens.Typography.labelMedium.adjusted(
    size: 15, lineHeight: 24, weight: AppWeight.heavy)
  public static let subtitleStyle = DesignTokens.Typography.labelMedium.adjusted(
    size: 12, lineHeight: 16, weight: AppWeight.strong)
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
  @Environment(\.readerBarTokens) private var tokens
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
public struct ReaderBarControl: Sendable {
  let icon: AppIcons
  let label: String
  let identifier: String

  public static let back = Self(icon: .ArrowBack, label: "Back to library", identifier: "reader-back")
}
public struct ReaderBarButton: View {
  let control: ReaderBarControl
  let onClick: () -> Void
  let active: Bool
  let enabled: Bool
  @Environment(\.readerBarTokens) private var tokens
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
    AppIconButton(
      control.icon, label: control.label, enabled: enabled, size: ReaderChromeDefaults.buttonSize,
      containerColor: active ? tokens.colors.accent.color : nil,
      contentColor: active
        ? tokens.colors.onAccent.color : tokens.colors.primaryText.color, action: onClick
    )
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
public struct ReaderPanel<Content: View>: View {
  let visible: Bool
  let placement: AppFloatingPanelPlacement
  let width: CGFloat
  let slot: ReaderPanelSlot
  let title: String?
  let onDismissRequest: () -> Void
  let testTag: String?
  let height: AppSheetHeight
  let content: Content
  public init(
    visible: Bool, placement: AppFloatingPanelPlacement, width: CGFloat, slot: ReaderPanelSlot,
    title: String? = nil, onDismissRequest: @escaping () -> Void, testTag: String? = nil,
    height: AppSheetHeight = .reader, @ViewBuilder content: () -> Content
  ) {
    self.visible = visible
    self.placement = placement
    self.width = width
    self.slot = slot
    self.title = title
    self.onDismissRequest = onDismissRequest
    self.testTag = testTag
    self.height = height
    self.content = content()
  }
  public var body: some View {
    AppFloatingPanel(
      visible: visible, placement: placement, width: width, title: title, onDismissRequest: onDismissRequest,
      topBarInset: slot.topBarInset, maxHeight: slot.sheetMaxHeight,
      windowHeight: slot.windowHeight, testTag: testTag, height: height
    ) { content }
  }
}
private struct ReaderChromeSurface: ViewModifier {
  @Environment(\.readerBarTokens) private var tokens
  @Environment(\.readerBarsOverDark) private var overDark
  @Environment(\.readerGlassEnabled) private var glass
  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: ReaderChromeDefaults.cornerRadius)
    if overDark {
      content.modifier(LoopReaderMaterial(ground: tokens.colors.fallbackPage.color,
                                         ink: tokens.colors.primaryText.color))
        .environment(\.colorScheme, .dark)
    } else if glass {
      content.appGlass(in: shape, container: tokens.containerToken)
    } else {
      content.background(tokens.colors.container.color, in: shape)
    }
  }
}
extension View {
  fileprivate func readerChromeSurface() -> some View { modifier(ReaderChromeSurface()).accessibilityElement(children: .contain) }
}
