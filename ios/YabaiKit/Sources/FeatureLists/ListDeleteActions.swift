import SwiftUI
import YabaiUI

struct ListDeleteActions: View {
  let cancel: () -> Void
  let confirm: () -> Void

  var body: some View {
    VStack(spacing: AppLayout.headingGap) {
      AppDialogDismissButton("Cancel", onClick: cancel)
      AppDialogConfirmButton("Delete", destructive: true, onClick: confirm)
    }
    .environment(\.appButtonFullWidth, true)
  }
}
