import CoreModel
import SwiftUI
import YabaiUI

public struct LibraryEmptyState: View {
  @Environment(\.loopColors) private var colors
  let source: SourceType
  let reason: LibraryEmptyReason
  let callbacks: LibraryScreenCallbacks
  let onSyncLibrary: (@MainActor @Sendable () -> Void)?
  public init(
    source: SourceType, searchActive: Bool = false, filtersActive: Bool = false,
    sourceUnreachable: Bool = false, sourceNotConnected: Bool = false,
    callbacks: LibraryScreenCallbacks = .init(), onSyncLibrary: (@MainActor @Sendable () -> Void)? = nil
  ) {
    self.source = source
    reason = libraryEmptyReason(
      searchActive: searchActive, filtersActive: filtersActive,
      sourceUnreachable: sourceUnreachable, sourceNotConnected: sourceNotConnected)
    self.callbacks = callbacks
    self.onSyncLibrary = onSyncLibrary
  }
  public var title: String {
    switch reason {
    case .NoSearchMatches: "No books match this search"
    case .NoFilterMatches: "No books match"
    case .SourceUnreachable: "Can't reach \(source.displayName())"
    case .SourceNotConnected: "\(source.displayName()) isn't connected"
    case .Empty: source == .LOCAL ? "Nothing here yet" : "No books yet"
    }
  }
  public var message: String {
    switch reason {
    case .NoSearchMatches: "Try fewer words, or search for an author or a series."
    case .NoFilterMatches: "Try a broader search or remove a filter."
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
  private func recovery(_ title: String, secondary: Bool = false, action: @escaping () -> Void) -> some View {
    AppButton(
      height: AppLayout.buttonHeight + AppLayout.headingGap,
      containerColor: secondary ? colors.raised : colors.action,
      contentColor: secondary ? colors.onBackground : colors.onAction, action: action
    ) {
      HStack(spacing: AppLayout.headingGap) {
        Text(title).loopText(LoopType.action)
        if !secondary { AppIcon(.ArrowForward, size: AppLayout.smallIcon) }
      }
    }.environment(\.appButtonFullWidth, true).padding(.top, AppLayout.headingGap)
  }

  public var body: some View {
    if reason == .NoSearchMatches {
      AppEmptyState(title, body: message, actions: {
        if let action = callbacks.onClearSearch {
          AppButton(containerColor: colors.action, contentColor: colors.onAction, action: action) {
            Text("Clear search").loopText(LoopType.action)
          }
        }
      }).foregroundStyle(colors.onBackground)
    } else {
      VStack(spacing: AppLayout.headingGap) {
        Text(title).loopText(LoopType.section.adjusted(size: 28, lineHeight: 34))
          .foregroundStyle(colors.onBackground).accessibilityAddTraits(.isHeader)
        Text(message).loopText(LoopType.body).foregroundStyle(colors.muted)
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
              recovery("Connect a server", secondary: callbacks.onImportFile != nil, action: action)
            }
          } else if let onSyncLibrary {
            recovery("Sync now", action: onSyncLibrary)
          }
        case .NoSearchMatches: EmptyView()
        }
      }.multilineTextAlignment(.center).padding(.horizontal, AppLayout.headingGap)
        .padding(.vertical, AppLayout.rowHeight + AppLayout.headingGap).frame(maxWidth: 480).frame(maxWidth: .infinity)
    }
  }
}
