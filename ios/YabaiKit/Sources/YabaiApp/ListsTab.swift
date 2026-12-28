import AppCore
import CoreModel
import FeatureLibrary
import FeatureLists
import FeatureSettings
import SwiftUI
import YabaiUI

struct ListsTab: View {
  @Environment(\.loopColors) private var colors
  private var flight: ListFlight { host.flight }
  let library: LibraryRoute
  let isFront: Bool
  @Environment(\.loopRailVisible) private var railed
  @Environment(\.accessibilityReduceMotion) private var reduced
  private var host: ListHosts { library.lists }

  var body: some View {
    @Bindable var state = host.state
    @Bindable var picker = host.picker
    let bar = host.route.bar
    ListFlightStage(flight: flight, open: host.pagePushed ? host.page : nil, art: host.folderArt,
      backEnabled: host.pagePushed && !host.editing,
      back: { state.back() }) {
      drawer
    } page: { page in
      ListPageHost(page: page, library: library)
    }
    .overlay {
      // A link or restored route can arrive before the first catalog.
      if host.pagePushed, host.page == nil, flight.waitingForLink {
        AppBackground {
          VStack {
            HStack {
              AppIconButton(.ArrowBack, label: "Back") { state.back() }
              Spacer()
              UserListPageToolbarItems(actions: bar.menu())
            }.padding(.horizontal, AppLayout.controlInset)
            Spacer()
          }
        }
      }
    }
    #if os(iOS)
    .toolbar(.hidden, for: .navigationBar)
    .background {
      if flight.colorUnderClock && isFront && !railed && !host.editing && !library.ui.isReading { LibraryStatusBar() }
    }
    #endif
    .background {
      if let filters = host.filters { LibraryFilterSheet(state: filters) }
    }
    .background {
      ListNameSheet(
        isPresented: $state.isNewListOpen, servers: host.presentation?.newServers ?? [],
        create: host.route.create).disabled(state.saving)
    }
    .appDialog(isPresented: $state.isSmartSourcePickOpen) {
      SmartSourceDialog(
        sources: host.presentation?.sources ?? [], pick: host.route.modes.pickSmartSource,
        buildRules: {
          state.isSmartSourcePickOpen = false
          state.smartDraft = SmartListDraft()
        },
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
    .task(latest: host.pickedURL) {
      guard let url = host.pickedURL else { return }
      do { try await host.importOrder(url) } catch { host.showError(error) }
      if host.pickedURL == url { host.pickedURL = nil }
    }
  }
  private var drawer: some View {
    let state = host.state
    let bar = host.route.bar
    let selecting = state.selection != nil
    return AppBackground {
      if let screen = host.screen {
        ListsScreen(
          state: screen, contentTopInset: AppLayout.gridGap, cover: host.cover, art: host.folderArt,
          searchQuery: Binding(get: { state.searchQuery }, set: host.query),
          library: .init(library.ui.selectedSource.displayName()) { host.searchLibrary?($0) },
          onScrolledChanged: { state.scrolled = $0 }
        )
        .modifier(
          ListSelection(selecting: selecting, close: { screen.select(nil) }) {
            ListsSelectionActions(state: screen)
          })
      }
    }
    .safeAreaInset(edge: .top, spacing: .zero) {
      if selecting, let screen = host.screen {
        HStack(spacing: AppLayout.headingGap) {
          AppIconButton(.Close, label: "Close") { screen.select(nil) }
          Text(bar.selectionTitle ?? "Select lists").loopText(LoopType.connectionTitle)
            .accessibilityAddTraits(.isHeader)
          Spacer()
          AppTextButton("Select all", action: screen.selectAll)
        }.padding(.horizontal, AppLayout.gutter).padding(.bottom, AppLayout.headingGap)
          .background(colors.background.ignoresSafeArea(edges: .top))
      } else if !state.searching {
        HStack(spacing: AppLayout.headingGap) {
          if state.filter != .All {
            AppIconButton(.ArrowBack, label: "Back to all lists") { state.back() }
          }
          Text("Lists").loopText(LoopType.connectionTitle).accessibilityAddTraits(.isHeader)
          Spacer()
          ListsToolbarItems(
            onNewSmart: bar.newSmart, onNewList: bar.newList,
            onImport: bar.requestImport, onWhatShows: bar.whatShows, onSelect: bar.selectSeveral)
        }.padding(.horizontal, AppLayout.gutter).padding(.bottom, AppLayout.headingGap)
          .background(colors.background.ignoresSafeArea(edges: .top))
          .modifier(HiddenUnderPage())
          .transition(.opacity)
      }
    }
    .appInteractiveBack(enabled: !selecting && (state.searching || state.filter != .All) && !host.pagePushed,
                        onChange: { _, _ in }) { commit, _ in
      if commit { withAnimation(reduced ? nil : AppMotion.listFold) { _ = state.back() } }
    }
  }
}

struct EmptyPresenter: View {
  var body: some View { Rectangle().opacity(.zero).frame(width: .zero, height: .zero) }
}

private struct ListPageHost: View {
  let page: UserListPageState
  let library: LibraryRoute
  var body: some View {
    let host = library.lists
    let model = host.graph.lists
    let bar = host.route.bar
    let back = { _ = host.state.back() }
    AppBackground {
      UserListPage(
        state: page, contentTopInset: .zero, cellSizeDp: library.ui.libraryGridCellSizeDp, cover: host.cover, art: host.folderArt,
        pileLibrary: ListPileLibrary(items: library.ui.items, progress: library.ui.displayProgressByItemId,
          pages: library.ui.displayPageCountByItemId, sessions: library.ui.journalSnapshot.sessions),
        onBack: back, preference: model.preferences[page.list.id] ?? .init(),
        onPin: { model.setPinned([page.list.id], pinned: $0) },
        onHide: { model.setHidden([page.list.id], hidden: $0) },
        onSetOrder: { model.setOrder(page.list, order: $0) },
        onSetHideFinished: { model.setHideFinished(page.list, hideFinished: $0) },
        keepDownloadedLine: host.downloadLine,
        onSetKeepDownloaded: { model.setKeepNextDownloaded(page.list, keep: $0) },
        onScrolledChanged: { host.state.scrolled = $0 },
        itemActionContext: library.itemActions(),
        onDeleteImported: host.graph.owner.onDeleteImportedItem,
        onRename: { host.route.rename(page.list, name: $0, description: $1) },
        onDelete: { host.route.delete(page.list) },
        selectionActions: UserListBookSelectionActions(
          state: page,
          onMoveToTop: { bar.changeBooks($0, remove: false) },
          onRemove: { bar.changeBooks($0, remove: true) })
      )
    }
  }
}

struct ListEditorHost: View {
  let host: ListHosts

  var body: some View {
    let bar = host.route.bar
    AppBackground {
      if let smart = host.smart {
        SmartListEditor(
          state: smart, contentTopInset: .zero, cover: host.cover,
          onDelete: host.route.deleteFromEditor
        )
        .safeAreaInset(edge: .bottom, spacing: .zero) {
          SmartListSaveAction(state: smart) { bar.save() }
            .reserveToastClearance()
        }
        .appTopBar(
          title: host.state.saving ? "Saving changes…" : host.editorTitle,
          actions: {
            AppTextButton("Discard", action: bar.cancelEditing)
          })
        .disabled(host.state.saving)
      } else if let manual = host.manual {
        UserListEditor(
          state: manual, contentTopInset: .zero, cover: host.cover,
          onDelete: host.route.deleteFromEditor
        )
        .safeAreaInset(edge: .bottom, spacing: .zero) {
          UserListSaveAction(state: manual) { bar.save() }
            .reserveToastClearance()
        }
        .appTopBar(
          title: host.state.saving ? "Saving changes…" : host.editorTitle,
          actions: {
            AppTextButton("Cancel", action: bar.cancelEditing)
          })
        .disabled(host.state.saving)
      }
    }
    #if os(iOS)
      .toolbar(.hidden, for: .tabBar)
    #endif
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
      .navigationBarBackButtonHidden(selecting)
    #endif
    .appInternalBackAction(enabled: selecting, action: close)
  }
}
