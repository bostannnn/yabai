import AppCore
import CoreModel
import FeatureLibrary
import FeatureLists
import FeatureSettings
import SwiftUI
import YabaiUI

struct ListsTab: View {
  let library: LibraryRoute
  private var host: ListHosts { library.lists }

  var body: some View {
    @Bindable var state = host.state
    @Bindable var picker = host.picker
    let bar = host.route.bar
    let selecting = state.selection != nil
    AppBackground {
      if let screen = host.screen {
        ListsScreen(
          state: screen, contentTopInset: .zero, cover: host.cover,
          onScrolledChanged: { state.scrolled = $0 }
        )
        .modifier(
          ListSelection(selecting: selecting, close: { screen.select(nil) }) {
            ListsSelectionActions(state: screen, title: bar.selectionTitle)
          })
      }
    }
    .appTopBar(
      surfaceVisible: state.scrolled,
      leading: {
        if !selecting && state.filter != .All {
          AppIconButton(.ArrowBack, label: "Back to all lists") { state.back() }
        }
      },
      actions: {
        if !selecting {
          ListsToolbarItems(
            onNewSmart: bar.newSmart, onNewList: bar.newList,
            onImport: bar.requestImport, onWhatShows: bar.whatShows, onSelect: bar.selectSeveral)
        }
      }
    )
    .appInternalBackAction(enabled: !selecting && state.filter != .All && !host.pagePushed) {
      state.back()
    }
    .navigationDestination(
      isPresented: Binding(
        get: { host.pagePushed },
        set: {
          if !$0 && host.pagePushed { state.back() }
        })
    ) {
      ListPageHost(library: library)
    }
    .appDialog(isPresented: $state.isNewListOpen) {
      ListNameDialog(
        servers: host.presentation?.newServers ?? [], create: host.route.create,
        dismiss: { state.isNewListOpen = false }).disabled(state.saving)
    }
    .appDialog(isPresented: $state.isSmartSourcePickOpen) {
      SmartSourceDialog(
        sources: host.presentation?.sources ?? [], pick: host.route.modes.pickSmartSource,
        dismiss: { state.isSmartSourcePickOpen = false })
    }
    .background {
      if let showing = host.showing {
        EmptyPresenter().modifier(
          WhatListsShowsSheet(
            isPresented: $state.isWhatListsShowsOpen, state: showing,
            onShowingChange: host.graph.lists.setShowing, onShowAgain: host.route.showAgain,
            onDismiss: { state.isWhatListsShowsOpen = false }))
      }
    }
    .filesImportPicker(isPresented: $picker.isPresented) { host.pickedURL = $0 }
    .task(id: host.pickedURL) {
      guard let url = host.pickedURL else { return }
      do { try await host.importOrder(url) } catch { host.showError(error) }
      if host.pickedURL == url { host.pickedURL = nil }
    }
  }
}

struct EmptyPresenter: View {
  var body: some View { Rectangle().opacity(.zero).frame(width: .zero, height: .zero) }
}

private struct ListPageHost: View {
  let library: LibraryRoute
  var body: some View {
    let host = library.lists
    let model = host.graph.lists
    let bar = host.route.bar
    let selecting = host.state.bookSelection != nil
    AppBackground {
      if let page = host.page {
        UserListPage(
          state: page, contentTopInset: .zero, cover: host.cover,
          onSetOrder: { model.setOrder(page.list, order: $0) },
          onSetHideFinished: { model.setHideFinished(page.list, hideFinished: $0) },
          keepDownloadedLine: host.downloadLine,
          onSetKeepDownloaded: { model.setKeepNextDownloaded(page.list, keep: $0) },
          onScrolledChanged: { host.state.scrolled = $0 },
          itemActionContext: library.itemActions(),
          onDeleteImported: host.graph.owner.onDeleteImportedItem,
          onRename: { host.route.rename(page.list, name: $0, description: $1) },
          onDelete: { host.route.delete(page.list) }
        )
        .id(textKey(page.list.id))
        .modifier(
          ListSelection(selecting: selecting, close: { page.select(nil) }) {
            UserListBookSelectionActions(
              state: page, canSelectAll: bar.canSelectAllBooks,
              onMoveToTop: {
                bar.changeBooks($0, remove: false, catalog: library.ui.items)
              },
              onRemove: {
                bar.changeBooks($0, remove: true, catalog: library.ui.items)
              })
          })
      }
    }
    .appTopBar(
      surfaceVisible: host.state.scrolled,
      actions: {
        if !selecting { UserListPageToolbarItems(actions: bar.menu()) }
      }
    )
    .background {
      if let filters = host.filters { LibraryFilterSheet(state: filters) }
    }
    .navigationDestination(
      isPresented: Binding(
        get: { host.editing }, set: { if !$0 && host.editing { bar.cancelEditing() } })
    ) {
      AppBackground {
        if let smart = host.smart {
          SmartListEditor(
            state: smart, contentTopInset: .zero, cover: host.cover,
            onDelete: host.route.deleteFromEditor
          )
          .disabled(host.state.saving)
          .appTopBar(
            title: host.state.saving ? "Saving changes…" : host.editorTitle,
            actions: {
              SmartListEditorToolbarItems(
                state: smart, onCancel: bar.cancelEditing,
                onSave: { _ in bar.save() }).disabled(host.state.saving)
            })
        } else if let manual = host.manual {
          UserListEditor(
            state: manual, contentTopInset: .zero, cover: host.cover,
            onDelete: host.route.deleteFromEditor
          )
          .disabled(host.state.saving)
          .appTopBar(
            title: host.state.saving ? "Saving changes…" : host.editorTitle,
            actions: {
              UserListEditorToolbarItems(
                state: manual, onCancel: bar.cancelEditing,
                onDone: { _ in bar.save() }).disabled(host.state.saving)
            })
        }
      }
      #if os(iOS)
        .toolbar(.hidden, for: .tabBar)
      #endif
    }
  }
}

private struct ListSelection<Actions: View>: ViewModifier {
  let selecting: Bool
  let close: () -> Void
  @ViewBuilder let actions: () -> Actions
  @Environment(\.appTheme) private var theme
  func body(content: Content) -> some View {
    content.safeAreaInset(edge: .bottom, spacing: .zero) {
      if selecting {
        actions().frame(maxWidth: .infinity).background(theme.colors[.surfaceContainerHigh].color)
      }
    }
    #if os(iOS)
      .toolbar(selecting ? .hidden : .automatic, for: .tabBar)
      .navigationBarBackButtonHidden(selecting)
    #endif
    .appInternalBackAction(enabled: selecting, action: close)
  }
}
