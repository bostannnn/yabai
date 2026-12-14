import CoreModel
import SwiftUI
import YabaiUI

public struct LibraryEmptyState: View {
  @Environment(\.loopColors) private var colors
  let source: SourceType
  let reason: LibraryEmptyReason
  let callbacks: LibraryScreenCallbacks
  public init(
    source: SourceType, searchActive: Bool = false, filtersActive: Bool = false,
    sourceUnreachable: Bool = false, sourceNotConnected: Bool = false,
    callbacks: LibraryScreenCallbacks = .init()
  ) {
    self.source = source
    reason = libraryEmptyReason(
      searchActive: searchActive, filtersActive: filtersActive,
      sourceUnreachable: sourceUnreachable, sourceNotConnected: sourceNotConnected)
    self.callbacks = callbacks
  }
  public var title: String {
    switch reason {
    case .NoSearchMatches: "No books match this search"
    case .NoFilterMatches: "No books match these filters"
    case .SourceUnreachable: "Can't reach \(source.displayName())"
    case .SourceNotConnected: "\(source.displayName()) isn't connected"
    case .Empty: "Nothing here yet"
    }
  }
  public var message: String {
    switch reason {
    case .NoSearchMatches: "Try fewer words, or search for an author or a series."
    case .NoFilterMatches: "Remove a filter, or clear them all to see the whole library."
    case .SourceUnreachable:
      "Check that the server is running and that this device can reach it, then try again."
    case .SourceNotConnected:
      "Add your \(source.displayName()) server in Settings, and its books show up here after the first sync."
    case .Empty:
      source == .LOCAL
        ? "Import an EPUB, PDF or comic from this device, or connect a Kavita or Grimmory server."
        : "Books added to \(source.displayName()) show up here after the next sync."
    }
  }
  private func primary(_ title: String, action: @escaping () -> Void) -> some View {
    AppButton(containerColor: colors.action, contentColor: colors.onAction, action: action) {
      Text(title).loopText(LoopType.action)
    }
  }
  public var body: some View {
    AppEmptyState(
      title, body: message,
      actions: {
        switch reason {
        case .NoFilterMatches: primary("Clear filters", action: callbacks.onClearFilters)
        case .SourceUnreachable:
          if let action = callbacks.onRetrySource { primary("Try again", action: action) }
        case .SourceNotConnected:
          if let action = callbacks.onConnectServer {
            primary("Connect \(source.displayName())", action: action)
          }
        case .Empty:
          if source == .LOCAL {
            if let action = callbacks.onImportFile { primary("Import a file", action: action) }
            if let action = callbacks.onConnectServer {
              AppButton(
                "Connect a server", kind: callbacks.onImportFile == nil ? .filled : .tonal,
                action: action)
            }
          }
        case .NoSearchMatches:
          if let action = callbacks.onClearSearch { primary("Clear search", action: action) }
        }
      }
    ).foregroundStyle(colors.onBackground)
  }
}
