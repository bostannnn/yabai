import CoreCommon
import CoreModel
import Observation
import SwiftUI
import YabaiUI

public struct LibraryMenuAction {
  let label: String
  let icon: String
  let action: () -> Void
  public init(_ label: String, icon: String, action: @escaping () -> Void) {
    self.label = label
    self.icon = icon
    self.action = action
  }
}

public struct LibraryTopBarMoreMenu: View {
  let firstOption: LibraryMenuAction?
  let onImportFile: () -> Void
  let refresh: LibraryRefreshAction?
  let onSelect: () -> Void
  let browse: LibraryBrowseControlsState?
  @State private var expanded = false
  @State private var sorting: LibraryBrowseControlsState?
  @State private var pending: (() -> Void)?
  public init(
    onImportFile: @escaping () -> Void, refresh: LibraryRefreshAction? = nil,
    browse: LibraryBrowseControlsState? = nil, firstOption: LibraryMenuAction? = nil,
    onSelect: @escaping () -> Void
  ) {
    self.onImportFile = onImportFile
    self.refresh = refresh
    self.browse = browse
    self.firstOption = firstOption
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
          LibraryBrowseOptionsContent(state: sorting)
        } primaryAction: { LoopPrimaryAction("Done", icon: .Check) { expanded = false } }
      } else {
        AppSheetLayout(title: "Library options", height: .content) {
          LibraryOptionRows(refresh: refresh, onImportFile: onImportFile, onSelect: onSelect,
            firstOption: firstOption, browse: browse, showSort: { sorting = $0 }) { action in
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
  var firstOption: LibraryMenuAction? = nil
  var browse: LibraryBrowseControlsState? = nil
  var showSort: ((LibraryBrowseControlsState) -> Void)? = nil
  let choose: (@escaping () -> Void) -> Void

  var body: some View {
    VStack(spacing: .zero) {
      if let firstOption {
        LoopMenuLink(firstOption.label, key: firstOption.icon) { choose(firstOption.action) }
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
extension LibraryScreenState {
  var showsSelectionGridOnly: Bool {
    input.foldPage == nil && selectionMode && input.addingToList == nil && input.filters.isEmpty && trimmed(input.searchQuery).isEmpty
  }
}

public struct LibrarySelectionTopBar: View {
  @Environment(\.loopOverReadingArt) private var overArt
  @Environment(\.loopColors) private var colors
  let state: LibraryScreenState
  public init(state: LibraryScreenState) { self.state = state }
  public var body: some View {
    if let name = state.input.addingToList {
      HStack(spacing: AppLayout.smallGap) {
        AppIconButton(.Close, label: "Stop adding") { state.callbacks.onCancelAdding?() }
        Text("Adding to “\(name)”").appTextStyle(DesignTokens.Typography.sectionHeading).lineLimit(1)
      }
    } else {
      LoopCommandPair(spread: true) {
        HStack(spacing: AppLayout.countGap) {
          cancel.keyboardShortcut(.cancelAction)
          Text("\(state.selectedIds.count) picked")
            .loopText(LoopControlType.heading, naturalHeight: true, relativeTo: .title)
            .accessibilityAddTraits(.isHeader)
        }
        AppButton(
          "Select all", enabled: state.selectedIds.count < state.allSelectableItems.count,
          kind: .text, height: AppLayout.menuItemHeight, horizontalPadding: .zero,
          contentColor: overArt ? colors.coverInk : nil, textStyle: LoopControlType.headerLink, action: state.selectAll
        ).appDynamicType().keyboardShortcut("a", modifiers: .command)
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
    HStack(spacing: LoopSelectionLayout.actionGap) {
      if canAdd || canDownload {
        LoopFooterButton(canAdd ? "Add to list" : "Download \(count)", icon: "next") {
          state.performSelection(canAdd ? .addToList : .download)
        }.disabled(count == 0)
      }
      if canAdd && canDownload {
        LoopRoundButton("download", label: "Download \(count)", showsDisc: false) {
          state.performSelection(.download)
        }.disabled(count == 0)
      }
      if state.callbacks.onMarkSelectionRead != nil {
        LoopRoundButton("more", label: "More for the selected books", showsDisc: false) {
          expanded = true
        }.disabled(count == 0)
      }
    }.padding(.horizontal, LoopSelectionLayout.inset).padding(.vertical, LoopSelectionLayout.footerInset)
      .frame(maxWidth: .infinity)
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
