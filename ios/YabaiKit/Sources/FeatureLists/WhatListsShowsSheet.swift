import CoreModel
import Observation
import SwiftUI
import YabaiUI

private let HiddenShownFirst = 5
private func countLabel(_ count: Int, _ one: String, _ many: String) -> String {
  count == 1 ? "1 \(one)" : "\(count) \(many)"
}
extension ModelOrderedSet where Element == SourceType {
  fileprivate func toggled(_ source: SourceType, hidden: Bool) -> Self {
    var result = self
    if hidden { result.insert(source) } else { result.remove(source) }
    return result
  }
}

@MainActor @Observable public final class WhatListsShowsState {
  public enum Switch: Hashable {
    case others(SourceType)
    case collections
    case empty(SourceType)
  }
  public struct Row: Identifiable {
    public var id: Switch
    public let title: String, line: String
    public let checked: Bool
  }
  public struct Section: Identifiable {
    public let id: SourceType
    public let rows: [Row]
  }
  public struct Hidden: Identifiable {
    public var id: [UInt16] { textKey(list.id) }
    public let list: UserList
    public let line: String
  }
  public private(set) var showing: ListsShowing
  public private(set) var sections: [Section] = []
  public private(set) var hidden: [Hidden] = []
  public private(set) var named: [Hidden] = []
  public private(set) var seeAllHidden = false
  public init(catalog: ListsCatalog) {
    showing = catalog.showing
    update(catalog: catalog)
  }
  public func update(catalog: ListsCatalog) {
    showing = catalog.showing
    sections = catalog.servers.map { source in
      let lists = catalog.listsOf(.Server(source))
      var rows: [Row] = []
      let others = lists.filter { $0.server?.isOwned == false }.count
      if others > 0 {
        rows.append(
          Row(
            id: .others(source), title: source.profile.sharedListsTitle,
            line: source.profile.sharedListsUsePromotedCount
              ? "\(others) promoted by someone else" : countLabel(others, "shelf", "shelves"),
            checked: !showing.hideOthers.contains(source)))
      }
      let collections = lists.filter { $0.kind == .ServerCollection }.count
      if collections > 0 {
        rows.append(
          Row(
            id: .collections, title: "Collections",
            line: countLabel(collections, "group of series", "groups of series"),
            checked: !showing.hideCollections))
      }
      let empty = lists.filter { $0.entries.isEmpty }.count
      if empty > 0 {
        rows.append(
          Row(
            id: .empty(source), title: source.profile.emptyListsTitle,
            line: empty == 1 ? "1 holds no books" : "\(empty) hold no books",
            checked: !showing.hideEmpty.contains(source)))
      }
      return Section(id: source, rows: rows)
    }
    hidden = catalog.listsOf(.All).filter { catalog.preference($0).hidden }.map { list in
      Hidden(
        list: list,
        line:
          "\(list.server?.sourceType.displayName() ?? "This device") · \(firstCharCase(list.rowLine(catalog.progressByItemId), upper: false))"
      )
    }
    updateNamed()
  }
  private func updateNamed() {
    named = seeAllHidden ? hidden : Array(hidden.prefix(HiddenShownFirst))
  }
  public var canSeeAll: Bool { !seeAllHidden && hidden.count > HiddenShownFirst }
  public func seeAll() {
    seeAllHidden = true
    updateNamed()
  }
  public func change(_ row: Row, onShowingChange: (ListsShowing) -> Void) {
    var next = showing
    switch row.id {
    case .others(let source):
      next.hideOthers = showing.hideOthers.toggled(source, hidden: row.checked)
    case .collections: next.hideCollections = row.checked
    case .empty(let source): next.hideEmpty = showing.hideEmpty.toggled(source, hidden: row.checked)
    }
    onShowingChange(next)
  }
  public func finish(_ mode: ListsFinished, onShowingChange: (ListsShowing) -> Void) {
    var next = showing
    next.finished = mode
    onShowingChange(next)
  }
}
public struct WhatListsShowsContent: View {
  let state: WhatListsShowsState
  @State private var selected: SourceType?
  let onShowingChange: (ListsShowing) -> Void, onShowAgain: (UserList) -> Void
  public init(
    state: WhatListsShowsState, onShowingChange: @escaping (ListsShowing) -> Void,
    onShowAgain: @escaping (UserList) -> Void
  ) {
    self.state = state
    self.onShowingChange = onShowingChange
    self.onShowAgain = onShowAgain
  }
  public var body: some View {
    VStack(spacing: .zero) {
      let section = state.sections.first { $0.id == selected } ?? state.sections.first
      if let section {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: AppLayout.inset) {
            ForEach(state.sections) { server in
              LoopViewTab(server.id.displayName(), selected: server.id == section.id) { selected = server.id }
            }
          }.padding(.horizontal, AppLayout.inset)
        }
        ForEach(section.rows) { row in
          AppSettingsRow(
            row.title, supporting: row.line,
            onClick: { state.change(row, onShowingChange: onShowingChange) }, showChevron: false,
            trailing: { AppSwitch(checked: row.checked, label: row.title, onCheckedChange: nil) })
        }
        AppSheetDivider()
      }
      AppSettingsRow("Lists you have read through", supporting: "Every book read")
      AppSegmentedRow {
        ForEach(ListsFinished.allCases, id: \.self) { mode in
          AppSegment(mode.label, selected: state.showing.finished == mode, loop: true) {
            state.finish(mode, onShowingChange: onShowingChange)
          }
        }
      }.padding(.horizontal, AppLayout.inset)
      if state.hidden.isEmpty {
        AppSettingsRow("Hidden", supporting: "No hidden lists.")
      } else {
        AppSheetDivider()
        AppSheetLabel("Hidden · \(state.hidden.count)")
        ForEach(state.named) { row in
          AppSettingsRow(
            row.list.name, supporting: row.line, showChevron: false,
            trailing: { AppTextButton("Show") { onShowAgain(row.list) } })
        }
        if state.canSeeAll {
          AppTextButton("See all \(state.hidden.count) hidden", action: state.seeAll).padding(
            .horizontal, AppLayout.headingGap)
        }
      }
    }
  }
}
public struct WhatListsShowsSheet: ViewModifier {
  @Binding var isPresented: Bool
  let state: WhatListsShowsState
  let onShowingChange: (ListsShowing) -> Void, onShowAgain: (UserList) -> Void,
    onDismiss: () -> Void
  public init(
    isPresented: Binding<Bool>, state: WhatListsShowsState,
    onShowingChange: @escaping (ListsShowing) -> Void,
    onShowAgain: @escaping (UserList) -> Void, onDismiss: @escaping () -> Void
  ) {
    _isPresented = isPresented
    self.state = state
    self.onShowingChange = onShowingChange
    self.onShowAgain = onShowAgain
    self.onDismiss = onDismiss
  }
  public func body(content: Content) -> some View {
    content.modifier(
      AppSideSheet(
        isPresented: $isPresented, title: "What Lists shows",
        subtitle: "On this device only. Nothing changes on the servers.", height: .content,
        onDismiss: onDismiss, loop: true
      ) {
        WhatListsShowsContent(
          state: state, onShowingChange: onShowingChange, onShowAgain: onShowAgain)
      } primaryAction: {
        LoopDoneButton { isPresented = false }
      })
  }
}
