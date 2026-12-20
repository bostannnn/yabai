import CoreCommon
import CoreModel
import Observation
import SwiftUI
import YabaiUI

public struct LibraryTopBarMoreMenu: View {
  let onImportFile: () -> Void
  let refresh: LibraryRefreshAction?
  let onSelect: () -> Void
  let shelvesHidden: Binding<Bool>?
  let browse: LibraryBrowseControlsState?
  @State private var expanded = false
  @State private var sorting: LibraryBrowseControlsState?
  @State private var pending: (() -> Void)?
  public init(
    onImportFile: @escaping () -> Void, refresh: LibraryRefreshAction? = nil,
    shelvesHidden: Binding<Bool>? = nil, browse: LibraryBrowseControlsState? = nil,
    onSelect: @escaping () -> Void
  ) {
    self.onImportFile = onImportFile
    self.refresh = refresh
    self.shelvesHidden = shelvesHidden
    self.browse = browse
    self.onSelect = onSelect
  }
  public var body: some View {
    Group {
      if refresh?.refreshing == true {
        AppIconButton(.MoreHoriz, label: "More options, refreshing the library") {
          expanded = true
        }.appProgressRing(progress: nil)
      } else {
        AppIconButton(.MoreHoriz, label: "More options") { expanded = true }
      }
    }
    .modifier(AppSheetPresentation(isPresented: $expanded, height: .content, onDismiss: {
      sorting = nil
      let action = pending
      pending = nil
      action?()
    }) {
      // Sort is a page in the open menu. Keep the same presenter and backdrop.
      if let sorting {
        AppSheetLayout(title: "Sort and display", height: .content, onBack: { self.sorting = nil }) {
          LibraryBrowseOptionsContent(state: sorting, onSelection: { expanded = false })
        } primaryAction: { LoopDoneButton { expanded = false } }
      } else {
        AppSheetLayout(title: "Library options", height: .content) {
          LibraryOptionRows(refresh: refresh, onImportFile: onImportFile, onSelect: onSelect,
            shelvesHidden: shelvesHidden, browse: browse, showSort: { sorting = $0 }) { action in
              pending = action
              expanded = false
            }
            .padding(.horizontal, LoopControlType.inset)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Library options")
            .appDynamicType()
        } primaryAction: { EmptyView() }
      }
    })
  }
}

struct LibraryOptionRows: View {
  let refresh: LibraryRefreshAction?
  let onImportFile: () -> Void
  let onSelect: () -> Void
  var shelvesHidden: Binding<Bool>? = nil
  var browse: LibraryBrowseControlsState? = nil
  var showSort: ((LibraryBrowseControlsState) -> Void)? = nil
  let choose: (@escaping () -> Void) -> Void

  var body: some View {
    VStack(spacing: .zero) {
      if let shelvesHidden {
        LoopMenuLink(shelvesHidden.wrappedValue ? "Show Continue reading" : "Hide Continue reading", key: "book") {
          choose { shelvesHidden.wrappedValue.toggle() }
        }
        AppDivider()
      }
      if let browse, let showSort {
        LoopMenuLink("Sort and display", key: "sequenceY", supporting: "\(browse.label) · \(browse.coverSize.label) covers") {
          showSort(browse)
        }
        AppDivider()
      }
      LoopMenuLink("Select books", key: "finish") { choose(onSelect) }
      AppDivider()
      LoopMenuLink("Import a file", key: "importY") { choose(onImportFile) }
      if let refresh {
        AppDivider()
        LoopMenuLink(refresh.refreshing ? "Refreshing library" : "Refresh library", key: "syncY",
                     enabled: refresh.enabled && !refresh.refreshing) { choose(refresh.onRefresh) }
      }
      Text("Long-press a cover for book actions.").loopText(LoopControlType.hint)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, AppLayout.gutter)
    }
  }
}
public struct LibrarySelectionTopBar: View {
  let state: LibraryScreenState
  public init(state: LibraryScreenState) { self.state = state }
  public var body: some View {
    HStack(spacing: AppLayout.smallGap) {
      if let name = state.input.addingToList {
        AppIconButton(.Close, label: "Stop adding") { state.callbacks.onCancelAdding?() }
        Text("Adding to “\(name)”").appTextStyle(DesignTokens.Typography.sectionHeading).lineLimit(1)
      } else {
        AppIconButton(.ArrowBack, label: "Cancel selection", action: state.closeSelection)
          .keyboardShortcut(.cancelAction)
        Text("\(state.selectedIds.count) selected").appTextStyle(
          DesignTokens.Typography.sectionHeading)
        Spacer(minLength: AppLayout.smallGap)
        AppTextButton(
          "Select all", enabled: state.selectedIds.count < state.allSelectableItems.count,
          action: state.selectAll).keyboardShortcut("a", modifiers: .command)
      }
    }
  }
}
public struct LibrarySelectionBottomBar: View {
  @Environment(\.loopColors) private var colors
  let state: LibraryScreenState
  @State private var expanded = false
  public init(state: LibraryScreenState) { self.state = state }
  public var body: some View {
    let count = state.selectedIds.count
    let canAdd = state.callbacks.onAddSelectionToList != nil
    let canDownload = state.input.source != .LOCAL
    HStack(spacing: AppLayout.headingGap) {
      if canAdd || canDownload {
        LoopPrimaryAction(canAdd ? "Add to list" : "Download \(count)", icon: canAdd ? .Checklist : .Download,
                          enabled: count > 0) {
          state.performSelection(canAdd ? .addToList : .download)
        }
      }
      if canAdd && canDownload {
        AppIconButton(.Download, label: "Download \(count)", enabled: count > 0, contentColor: colors.onBackground) {
          state.performSelection(.download)
        }
      }
      if state.callbacks.onMarkSelectionRead != nil {
        AppIconButton(.MoreHoriz, label: "More for the selected books", enabled: count > 0,
                      contentColor: colors.onBackground) { expanded = true }
      }
    }.padding(.horizontal, AppLayout.gutter).padding(.vertical, AppLayout.headingGap)
      .background(colors.background)
      .modifier(AppSideSheet(isPresented: $expanded, title: "Selected titles", subtitle: "\(count) selected",
                             height: .content, loop: true) {
        let selected = ModelStringSet(state.selectedIds)
        let preview = state.allSelectableItems.lazy.filter { selected.contains($0.id) }.prefix(4)
        HStack(spacing: AppLayout.headingGap) {
          ForEach(Array(preview), id: \.id) { item in
            VisibleResolvedLibraryCover(
              item: item, coverImageUrlProvider: state.coverURL, onCoverVisible: state.onCoverVisible
            ).frame(width: 40, height: 60)
          }
        }.frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.headingGap)
          .accessibilityHidden(true)
        LibraryBulkRows { read in
          expanded = false
          state.performSelection(.markRead(read))
        }
      })
      .onChange(of: count) { _, value in if value == 0 { expanded = false } }
  }
}
struct LibraryBulkRows: View {
  let mark: (Bool) -> Void
  var body: some View {
    VStack(spacing: .zero) {
      AppMenuItem("Mark finished", leadingIcon: .Check) { mark(true) }
      AppDivider()
      AppMenuItem("Mark unread", leadingIcon: .History) { mark(false) }
    }
  }
}

/// The original tip is retained as state but is not shown: its long-press-to-select wording is false on iPhone.
@MainActor @Observable public final class LibrarySelectionTip {
  public private(set) var shouldShow = false
  @ObservationIgnored private var hasSelected: Bool?
  @ObservationIgnored private let preferences: any StartupPreferences
  public init(
    preferences: any StartupPreferences = UserDefaultsStartupPreferences(suiteName: "library_tips")
  ) { self.preferences = preferences }
  public func load() async {
    let selected = await Self.read(preferences)
    if hasSelected == nil {
      hasSelected = selected
      shouldShow = !selected
    }
  }
  @concurrent private static func read(_ preferences: any StartupPreferences) async -> Bool {
    preferences.getBoolean("has_selected_books") ?? false
  }
  public func markSelected() {
    guard hasSelected != true else { return }
    hasSelected = true
    shouldShow = false
    preferences.commit(.init([.putBoolean(key: "has_selected_books", value: true)]))
  }
}
