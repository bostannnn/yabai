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
        AppIconButton(.Close, label: "Cancel selection", action: state.closeSelection)
        Text("\(state.selectedIds.count) selected").appTextStyle(
          DesignTokens.Typography.sectionHeading)
        Spacer(minLength: AppLayout.smallGap)
        AppTextButton(
          "Select all", enabled: state.selectedIds.count < state.allSelectableItems.count,
          action: state.selectAll)
      }
    }
  }
}
public struct LibrarySelectionBottomBar: View {
  @Environment(\.appTheme) private var theme
  let state: LibraryScreenState
  @State private var expanded = false
  public init(state: LibraryScreenState) { self.state = state }
  public var body: some View {
    HStack(spacing: AppLayout.smallGap) {
      if state.callbacks.onAddSelectionToList != nil {
        AppTextButton("Add to list", enabled: !state.selectedIds.isEmpty) {
          state.performSelection(.addToList)
        }
      }
      AppButton(
        state.selectedIds.isEmpty ? "Download" : "Download \(state.selectedIds.count)",
        enabled: !state.selectedIds.isEmpty,
        containerColor: theme.colors[.onSurfaceSelected].color,
        contentColor: theme.colors[.surfaceSelected].color
      ) { state.performSelection(.download) }
      if state.callbacks.onMarkSelectionRead != nil {
        AppMenu(expanded: $expanded) {
          AppIconButton(
            .MoreHoriz, label: "More for the selected books", enabled: !state.selectedIds.isEmpty
          ) { expanded = true }
        } content: {
          AppMenuItem("Mark finished", leadingIcon: .Check) {
            expanded = false
            state.performSelection(.markRead(true))
          }
          AppMenuItem("Mark unread", leadingIcon: .History) {
            expanded = false
            state.performSelection(.markRead(false))
          }
        }
      }
    }.padding(AppLayout.gutter).frame(maxWidth: .infinity).background(
      theme.colors[.surfaceSelected].color)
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
