import CoreModel
import SwiftUI
import YabaiUI

/// Watches for Edit account being left, so that a half-typed address never stays on as the server's own.
@MainActor final class RestoreAccountOwner {
  private var editing: SourceType?

  /// Back to the server ends a sign-in too. Leaving Settings for another tab lets one that is under way finish.
  func update(page: SettingsPage?, inSettings: Bool, sources: () -> [SourceSettingsEntry]) {
    var now: SourceType?
    if inSettings, case .sourceDetail(let source, .account) = page { now = source }
    defer { editing = now }
    guard let left = editing, left != now, let entry = sources().first(where: { $0.sourceType == left })
    else { return }
    if inSettings || !entry.connection.isConnecting { entry.actions.onCancelConnect() }
  }
}

/// Mount it on a view that stays on screen when the tab changes: a hidden tab's own views do not hear of it.
public struct RestoreAccountOnLeave: ViewModifier {
  let page: SettingsPage?
  let inSettings: Bool
  let sources: () -> [SourceSettingsEntry]
  @State private var owner = RestoreAccountOwner()

  public init(page: SettingsPage?, inSettings: Bool, sources: @escaping () -> [SourceSettingsEntry]) {
    self.page = page
    self.inSettings = inSettings
    self.sources = sources
  }

  private struct Place: Equatable {
    let page: SettingsPage?
    let inSettings: Bool
  }

  public func body(content: Content) -> some View {
    content.onLatest(of: Place(page: page, inSettings: inSettings), initial: true) { _, place in
      owner.update(page: place.page, inSettings: place.inSettings, sources: sources)
    }
  }
}
