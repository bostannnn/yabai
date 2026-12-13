import SwiftUI
import YabaiUI

@MainActor @Observable public final class ReaderDockReach {
  public var value: CGFloat = 0
  public init() {}
}
private struct LocalReaderDockReach: EnvironmentKey {
  static let defaultValue: ReaderDockReach? = nil
}
private struct ReaderGlassKey: EnvironmentKey { static let defaultValue = true }
extension EnvironmentValues {
  public var readerDockReach: ReaderDockReach? {
    get { self[LocalReaderDockReach.self] }
    set { self[LocalReaderDockReach.self] = newValue }
  }
  public var readerGlassEnabled: Bool {
    get { self[ReaderGlassKey.self] }
    set { self[ReaderGlassKey.self] = newValue }
  }
}
public struct ReaderBarsVisiblePreference: PreferenceKey {
  public static let defaultValue = true
  // A sibling without a reader overlay contributes the default. It must not undo a hidden report.
  public static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value && nextValue() }
}
public let ReaderToastGap = AppLayout.controlInset
public let ReaderToastPageClearance: CGFloat = 44
public struct ReaderToastPlacement: Equatable, Sendable {
  public let bottomPadding: CGFloat
  public let aboveNavigationBar: Bool
}
public func readerToastPlacement(barsVisible: Bool, dockReach: CGFloat) -> ReaderToastPlacement {
  let above = barsVisible && dockReach > 0
  return .init(
    bottomPadding: above ? dockReach + ReaderToastGap : ReaderToastPageClearance,
    aboveNavigationBar: !above)
}
// The dock button and slider straddle the page in VoiceOver. Keep them
// siblings of the page container, not nested in a separate chrome group.
enum ReaderReadingOrder {
  static let topBar: Double = 3
  static let dockAction: Double = 2
  static let page: Double = 1
}

public struct ImmersiveReaderOverlay<Content: View, Overlay: View, Indicator: View, Sheet: View>:
  View
{
  let overlayState: ReaderOverlayState
  let autoHideDelayMillis: Int64
  let glass: Bool
  let content: Content
  let overlay: Overlay
  let pageIndicator: Indicator
  let sheet: Sheet
  @State private var dockReach = ReaderDockReach()
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  public init(
    overlayState: ReaderOverlayState, autoHideDelayMillis: Int64, glass: Bool = true,
    @ViewBuilder pageIndicator: () -> Indicator = { EmptyView() },
    @ViewBuilder sheet: () -> Sheet = { EmptyView() },
    @ViewBuilder content: () -> Content, @ViewBuilder overlay: () -> Overlay
  ) {
    self.overlayState = overlayState
    self.autoHideDelayMillis = autoHideDelayMillis
    self.glass = glass
    self.pageIndicator = pageIndicator()
    self.sheet = sheet()
    self.content = content()
    self.overlay = overlay()
  }
  private struct HideKey: Hashable {
    let visible: Bool
    let tick: Int64
    let delay: Int64
  }
  public var body: some View {
    let toast = readerToastPlacement(
      barsVisible: overlayState.isVisible, dockReach: dockReach.value)
    ZStack {
      content.accessibilityElement(children: .contain).accessibilitySortPriority(ReaderReadingOrder.page)
      if !overlayState.isVisible { pageIndicator.transition(.opacity) }
      if overlayState.isVisible { overlay.transition(.opacity).zIndex(1) }
      sheet.zIndex(1.5)
      AppToastHost(bottomPadding: toast.bottomPadding, aboveNavigationBar: toast.aboveNavigationBar)
        .zIndex(2)
    }.frame(maxWidth: .infinity, maxHeight: .infinity)
      .environment(\.readerDockReach, dockReach).environment(\.readerGlassEnabled, glass)
      .preference(key: ReaderBarsVisiblePreference.self, value: overlayState.isVisible)
      .animation(reduceMotion ? nil : AppMotion.effects, value: overlayState.isVisible)
      .task(
        id: HideKey(
          visible: overlayState.isVisible, tick: overlayState.interactionTick,
          delay: autoHideDelayMillis)
      ) {
        guard overlayState.isVisible, autoHideDelayMillis > 0 else { return }
        do {
          try await Task.sleep(for: .milliseconds(autoHideDelayMillis))
          try Task.checkCancellation()
        } catch { return }
        overlayState.hide()
      }
  }
}
