import SwiftUI
import YabaiUI

/// The drawer keeps its SwiftUI identity (including its native scroll view).
package struct ListsPageOverlay<Drawer: View, Page: View>: View {
  let open: Bool
  let drawer: Drawer
  let page: Page
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  package init(open: Bool, @ViewBuilder drawer: () -> Drawer, @ViewBuilder page: () -> Page) {
    self.open = open
    self.drawer = drawer()
    self.page = page()
  }

  package var body: some View {
    ZStack {
      drawer.accessibilityHidden(open).allowsHitTesting(!open)
      if open { page.transition(.opacity).zIndex(1) }
    }
    .animation(reduceMotion ? nil : AppMotion.effects, value: open)
  }
}
