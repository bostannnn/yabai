import CoreModel
import SwiftUI
import YabaiUI

/// The same book can be in Continue, the shelf and the grid simultaneously.
/// Keep the originating view's namespace through dismissal, even on a related title.
package struct LibraryBookZoom: ViewModifier {
  @State private var origin: LoopSheetOrigin?
  package init() {}
  package func body(content: Content) -> some View {
    content.environment(\.bookOrigin, $origin).environment(\.loopSheetSelection, origin)
  }
}

extension EnvironmentValues {
  @Entry var bookOrigin: Binding<LoopSheetOrigin?>? = nil
  @Entry var gridNamespace: Namespace.ID? = nil
}

struct GridJacketOrigin: ViewModifier {
  @Environment(\.gridNamespace) private var namespace
  let id: String?

  func body(content: Content) -> some View {
    content.modifier(LoopSheetSource(origin: id.flatMap { key in
      namespace.map { LoopSheetOrigin(namespace: $0, key: textKey(key)) }
    }))
  }
}
