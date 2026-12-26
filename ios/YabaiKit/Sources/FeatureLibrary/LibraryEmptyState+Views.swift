import CoreModel
import SwiftUI
import YabaiUI

public struct LibraryEmptyState: View {
  @Environment(\.loopColors) private var colors
  let source: SourceType
  let viewCopy: (String, String)?
  let reason: LibraryEmptyReason
  let callbacks: LibraryScreenCallbacks
  let onSyncLibrary: (@MainActor @Sendable () -> Void)?
  public init(
    source: SourceType, searchActive: Bool = false, filtersActive: Bool = false,
    view: LibraryView? = nil, sourceUnreachable: Bool = false, sourceNotConnected: Bool = false,
    callbacks: LibraryScreenCallbacks = .init(), onSyncLibrary: (@MainActor @Sendable () -> Void)? = nil
  ) {
    self.source = source
    viewCopy = view.flatMap(emptyViewCopy)
    reason = libraryEmptyReason(
      searchActive: searchActive, filtersActive: filtersActive,
      sourceUnreachable: sourceUnreachable, sourceNotConnected: sourceNotConnected)
    self.callbacks = callbacks
    self.onSyncLibrary = onSyncLibrary
  }
  public var title: String {
    switch reason {
    case .NoSearchMatches: "No books match this search"
    case .NoFilterMatches: viewCopy?.0 ?? "No books match"
    case .SourceUnreachable: "Can't reach \(source.displayName())"
    case .SourceNotConnected: "\(source.displayName()) isn't connected"
    case .Empty: source == .LOCAL ? "Nothing here yet" : "No books yet"
    }
  }
  public var message: String {
    switch reason {
    case .NoSearchMatches: "Try fewer words, or search for an author or a series."
    case .NoFilterMatches: viewCopy?.1 ?? "Try a broader search or remove a filter."
    case .SourceUnreachable:
      "Check the address or your connection."
    case .SourceNotConnected:
      "Sign in to browse this library."
    case .Empty:
      source == .LOCAL
        ? "Open an EPUB, PDF, CBZ or CBR file from this device."
        : "Books added to \(source.displayName()) will appear after the next sync."
    }
  }

  private func recovery(_ title: String, action: @escaping () -> Void) -> some View {
    LoopPrimaryAction(title, icon: .ArrowForward, action: action)
      .padding(.top, AppLayout.headingGap)
  }

  public var body: some View {
    VStack(spacing: .zero) {
      LoopRecoveryLayout.catalogInset
      LoopEmptyMessage(title, body: message) {
        switch reason {
        case .NoFilterMatches: recovery("Show all titles", action: callbacks.onClearFilters)
        case .SourceUnreachable:
          if let action = callbacks.onRetrySource { recovery("Try again", action: action) }
        case .SourceNotConnected:
          if let action = callbacks.onConnectServer { recovery("Connect", action: action) }
        case .Empty:
          if source == .LOCAL {
            if let action = callbacks.onImportFile { recovery("Import a file", action: action) }
            if let action = callbacks.onConnectServer {
              if callbacks.onImportFile == nil {
                recovery("Connect a server", action: action)
              } else {
                AppButton("Connect a server", kind: .tonal, height: LoopRecoveryLayout.actionHeight,
                          containerColor: colors.soft, contentColor: colors.action,
                          textStyle: LoopControlType.minor, action: action)
                  .appDynamicType().environment(\.appButtonFullWidth, true)
                  .padding(.top, AppLayout.gridGap)
              }
            }
          } else if let onSyncLibrary {
            recovery("Sync now", action: onSyncLibrary)
          }
        case .NoSearchMatches:
          if let action = callbacks.onClearSearch { recovery("Clear search", action: action) }
        }
      }.frame(maxWidth: .infinity)
    }.padding(.vertical, AppLayout.sectionGap)
  }
}
