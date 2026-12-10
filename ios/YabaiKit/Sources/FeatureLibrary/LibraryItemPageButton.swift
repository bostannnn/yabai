import CoreModel
import SwiftUI

public struct LibraryItemPageButton: View {
  let item: ReadableItem
  let context: LibraryItemActionContext
  let style: LibraryItemMenuButtonStyle
  public init(
    item: ReadableItem, actionContext: LibraryItemActionContext,
    buttonStyle: LibraryItemMenuButtonStyle = .CompactOverlay
  ) {
    self.item = item
    context = actionContext
    style = buttonStyle
  }
  public var body: some View {
    LibraryItemMenuButton(style: style) { context.onOpenItemPage(item) }
  }
}
