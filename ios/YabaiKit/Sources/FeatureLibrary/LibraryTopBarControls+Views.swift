import CoreCommon
import CoreModel
import Observation
import SwiftUI
import YabaiUI

public struct LibraryTopBarMoreMenu: View {
  let onImportFile: () -> Void
  let refresh: LibraryRefreshAction?
  let onSelect: () -> Void
  @State private var expanded = false
  public init(
    onImportFile: @escaping () -> Void, refresh: LibraryRefreshAction? = nil,
    onSelect: @escaping () -> Void
  ) {
    self.onImportFile = onImportFile
    self.refresh = refresh
    self.onSelect = onSelect
  }
  public var body: some View {
    AppMenu(expanded: $expanded) {
      Group {
        if refresh?.refreshing == true {
          AppIconButton(.MoreHoriz, label: "More options, refreshing the library") {
            expanded = true
          }.appProgressRing(progress: nil)
        } else {
          AppIconButton(.MoreHoriz, label: "More options") { expanded = true }
        }
      }
    } content: {
      AppMenuItem("Import a file", leadingIcon: .Add) {
        expanded = false
        onImportFile()
      }
      if let refresh {
        AppMenuItem(
          refresh.refreshing ? "Refreshing library" : "Refresh library", leadingIcon: .Refresh,
          enabled: refresh.enabled && !refresh.refreshing
        ) {
          expanded = false
          refresh.onRefresh()
        }
      }
      AppMenuItem("Select", leadingIcon: .Check) {
        expanded = false
        onSelect()
      }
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
    HStack(spacing: AppLayout.headingGap) {
      LoopPrimaryAction(canAdd ? "Add to list" : "Download \(count)", icon: canAdd ? .Checklist : .Download,
                        enabled: count > 0) {
        state.performSelection(canAdd ? .addToList : .download)
      }
      if canAdd {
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
        VStack(spacing: .zero) {
          AppMenuItem("Mark finished", leadingIcon: .Check) {
            expanded = false
            state.performSelection(.markRead(true))
          }
          AppDivider()
          AppMenuItem("Mark unread", leadingIcon: .History) {
            expanded = false
            state.performSelection(.markRead(false))
          }
        }
      })
      .onChange(of: count) { _, value in if value == 0 { expanded = false } }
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
