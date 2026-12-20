import CoreModel
import SwiftUI
import YabaiUI

public struct LibraryDeleteImportedItemDialog: View {
  let provider: LibraryCoverURLProvider?
  let item: ReadableItem
  let dismiss: () -> Void
  let confirm: (ReadableItem) -> Void
  public init(
    item: ReadableItem, onDismiss: @escaping () -> Void,
    coverImageUrlProvider: LibraryCoverURLProvider? = nil,
    onConfirmDelete: @escaping (ReadableItem) -> Void
  ) {
    provider = coverImageUrlProvider
    self.item = item
    dismiss = onDismiss
    confirm = onConfirmDelete
  }
  public var body: some View {
    AppDialogCard("Remove from library?") {
      Text(
        "\(item.libraryDisplayLabel()) will leave Local. Reading progress on this device will be cleared. The original file stays in Files."
      )
    } leading: {
      if let provider {
        LibraryCover(item: item, coverURL: provider(item, .Grid)).frame(
          width: AppLayout.dialogLeadingSize
        ).aspectRatio(CGFloat(LibraryCoverAspectRatio), contentMode: .fit)
      }
    } actions: {
      VStack(spacing: AppLayout.gridGap) {
        AppDialogDismissButton("Cancel", onClick: dismiss)
        AppDialogConfirmButton("Remove", destructive: true) { confirm(item) }
      }
      .environment(\.appButtonFullWidth, true)
    }
  }
}
