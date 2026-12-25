import AppCore
import FeatureSettings
import SwiftUI
import YabaiUI

/// Keep access to the security-scoped URL in the importer. Dismissing progress
/// leaves the import running, and an unreadable document can still be retried.
@MainActor @Observable final class LibraryImportPresentation {
  var presented = false
  var chooseAgain = false
  private(set) var unreadable = false
  private(set) var fileName = ""
  private(set) var inFlight = false

  func start(_ url: URL, owner: AppViewModel, files: FilesImportState) {
    // If a second pick follows dismissal, keep the first task and its feedback independent.
    guard !inFlight else {
      owner.importPickedBook(url) { [weak files] in files?.present() }
      return
    }
    fileName = url.lastPathComponent
    inFlight = true
    unreadable = false
    presented = true
    owner.importFromLibrary(url) { [weak self] in
      self?.unreadable = true
      self?.presented = true
    } finished: { [weak self] _ in
      guard let self else { return }
      inFlight = false
      if !unreadable { presented = false }
    }
  }
}

struct LibraryImportSheet: ViewModifier {
  @Bindable var state: LibraryImportPresentation
  let files: FilesImportState
  @Environment(\.loopColors) private var colors

  func body(content: Content) -> some View {
    content.modifier(AppSideSheet(
      isPresented: $state.presented,
      title: state.unreadable ? "Can’t read this file" : "Importing", height: .content,
      onDismiss: {
        if state.chooseAgain {
          state.chooseAgain = false
          files.present()
        }
      }, loop: true
    ) {
      VStack(alignment: .leading, spacing: AppLayout.inset) {
        HStack(spacing: AppLayout.inset) {
          AppIcon(.Description).foregroundStyle(colors.action).accessibilityHidden(true)
          VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            Text(verbatim: state.fileName)
              .loopText(state.unreadable ? LoopType.body : LoopType.synopsis)
            Text(state.unreadable ? "Unsupported or damaged file" : "Preparing your offline copy")
              .loopText(LoopType.caption)
          }
        }
        if state.unreadable {
          Text("Choose an EPUB, PDF, CBZ or CBR file you can open on this device.")
            .loopText(LoopType.body)
        } else {
          AppProgressBar(fraction: nil)
        }
      }.frame(maxWidth: .infinity, alignment: .leading).padding(AppLayout.inset)
    } primaryAction: {
      if state.unreadable {
        LoopPrimaryAction("Choose another", icon: .ArrowForward) {
          state.chooseAgain = true
          state.presented = false
        }
      }
    })
  }
}
