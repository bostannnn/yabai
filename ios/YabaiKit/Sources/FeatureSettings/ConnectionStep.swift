import CoreModel
import SwiftUI
import YabaiUI

/// Signing in on the first launch: the form, then the wait, then what went wrong with a way back to the form.
struct ConnectionStep: View {
  let entry: SourceSettingsEntry
  let form: ServerFormOwner.Presentation
  let cancel: () -> Void
  /// Leaves a form opened over a server that is already signed in.
  let closeForm: (() -> Void)?
  let connect: () -> Void
  @State private var editing: Bool
  private static let failedHint = "Check your server address and credentials, then try again."

  init(
    entry: SourceSettingsEntry, form: ServerFormOwner.Presentation, initiallyEditing: Bool = false,
    cancel: @escaping () -> Void, closeForm: (() -> Void)? = nil, connect: @escaping () -> Void
  ) {
    self.entry = entry
    self.form = form
    self.cancel = cancel
    self.closeForm = closeForm
    self.connect = connect
    _editing = State(initialValue: initiallyEditing)
  }

  private func submit() {
    editing = false
    connect()
  }

  var body: some View {
    let connection = entry.connection
    if form.connecting {
      SourceStartPage {
        SourceHeading(source: entry.sourceType, status: "Connecting")
        if let message = connection.message { SourceStartLead(message) }
      } actions: {
        AppProgressBar(fraction: nil).padding(.vertical, AppLayout.gridGap)
        LoopSecondaryAction("Cancel", action: cancel)
      }
    } else if connection.isError && !editing {
      SourceStartPage {
        SourceHeading(source: entry.sourceType, status: "Can't connect")
        ServerProblemText(problem: form.problem ?? ServerProblem(Self.failedHint), lead: true)
      } actions: {
        LoopPrimaryAction("Try again", icon: .Refresh, enabled: connection.canSubmit, action: submit)
        LoopSecondaryAction("Edit details") { editing = true }
      }
    } else {
      SourceStartPage(startsAtTop: true) {
        SourceHeading(source: entry.sourceType)
        SourceStartLead("Sign in with the account you use on your server.")
      } actions: {
        ServerConnectionForm(model: form, actions: entry.actions, connect: submit, cancel: cancel)
        if let closeForm { LoopSecondaryAction("Cancel", action: closeForm) }
      }
    }
  }
}
