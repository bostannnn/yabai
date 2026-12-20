import CoreModel
import SwiftUI
import YabaiUI

/// The Book actions entry complements the direct actions on the native menu. Removal stays on the
/// native menu and the details page with their existing confirmation paths.
struct LibraryQuickActions: ViewModifier {
  @Namespace private var grid
  @Environment(\.bookOrigin) private var origin
  let state: LibraryScreenState
  @State private var pending: (() -> Void)?

  func body(content: Content) -> some View {
    content.environment(\.gridNamespace, grid).modifier(AppSideSheet(
      isPresented: Binding(get: { state.quickBook != nil }, set: { if !$0 { state.quickBook = nil } }),
      title: "Book actions", height: .content, onDismiss: {
        let action = pending
        pending = nil
        action?()
      }, loop: true
    ) {
      if let item = state.quickBook {
        VStack(spacing: .zero) {
          AppBookRow(item.libraryPrimaryText(), titleStyle: LoopType.compactTitle,
                     coverWidth: 54, titleLineLimit: nil) {
            ResolvedLibraryCover(item: item, coverImageUrlProvider: state.coverURL, showReadBadge: false)
          } supporting: {
            let progress = state.effectiveContext.progressByItemId[item.id]
            let status = progress?.isComplete == true ? "Finished" : try? progress?.tileLabel
            let line = [item.librarySecondaryText(), status].compactMap { $0 }.joined(separator: " · ")
            if !line.isEmpty { AppBookRowLine(line, maxLines: 2) }
          }
          .appDynamicType()
          .padding(.horizontal, LoopBookLayout.inset)
          row("Book details", .MenuBook) {
            origin?.wrappedValue = LoopSheetOrigin(namespace: grid, key: textKey(item.id))
            state.perform(.bookPage, item: item)
          }
          row(item.isSeriesContainer ? "Show issues" : "Read", .ArrowForward) { state.tap(item) }
          ForEach(Array(state.menuEntries(for: item).enumerated()), id: \.offset) { _, entry in
            if let icon = icon(entry.action) {
              row(entry.title, icon, enabled: entry.enabled) { state.perform(entry.action, item: item) }
            }
          }
        }
      }
    })
  }

  private func icon(_ action: LibraryItemMenuAction) -> AppIcons? {
    switch action {
    case .addToList: .Add
    case .download, .downloading: .Download
    case .markRead(let read): read ? .Check : .History
    case .select: .Checklist
    default: nil
    }
  }

  private func key(_ icon: AppIcons) -> String {
    switch icon {
    case .Add: "addlist"
    case .History: "redo"
    case .Download: "download"
    case .ArrowForward: "book"
    case .Check, .Checklist: "finish"
    default: "pageY"
    }
  }

  private func row(_ title: String, _ icon: AppIcons, enabled: Bool = true, action: @escaping () -> Void) -> some View {
    VStack(spacing: .zero) {
      AppDivider(alpha: AppLayout.dividerAlpha).padding(.horizontal, AppLayout.inset)
      LoopMenuLink(title, key: key(icon), enabled: enabled) {
        pending = action
        state.quickBook = nil
      }.padding(.horizontal, LoopControlType.inset)
      .appDynamicType()
    }
  }
}
