import SwiftUI

/// Back where no page was pushed: a selection, the results of a search, a book opened from another book's page.
/// Native pushed pages keep NavigationStack's own Back; their host can use this one to close something of its own first.
public extension View {
  func appInternalBackAction(enabled: Bool, action: @escaping () -> Void) -> some View {
    appInteractiveBack(enabled: enabled, onChange: { _, _ in }) { commits, _ in
      if commits { action() }
    }
  }
}
