import YabaiUI

/// A pending page still offers the two device preferences while its snapshot is absent.
@MainActor public func listPageMenu(
  list: UserList?, preference: ListPreference, onEdit: @escaping () -> Void,
  onAddBooks: (() -> Void)?, canSelect: Bool? = nil, onSelect: @escaping () -> Void, onRename: @escaping () -> Void,
  onEditOrder: (() -> Void)? = nil, keepDownloadedLine: String? = nil,
  onSetKeepDownloaded: ((Bool) -> Void)? = nil,
  onPin: @escaping (Bool) -> Void, onHide: @escaping (Bool) -> Void, onDelete: @escaping () -> Void
) -> [AppContextAction] {
  var result: [AppContextAction] = []
  if let list, list.isEditable && list.smart != nil {
    result.append(
      .init(
        id: "filters", title: "Change filters",
        supporting: list.changesInFilters
          ? "Opens Filters with this list's picks" : "Its rules", icon: .Tune, action: onEdit))
  }
  if let onAddBooks {
    result.append(
      .init(id: "add", title: "Add books", supporting: "Pick them in the library", icon: .Add) {
        onAddBooks()
      })
  }
  if let list, list.isEditable, list.smart == nil, list.kind != .ServerMagicShelf, let onEditOrder {
    result.append(.init(id: "edit", title: "Edit", supporting: "Order and books", icon: .Edit, action: onEditOrder))
  }
  if canSelect ?? (onAddBooks != nil && list?.entries.isEmpty == false) {
    result.append(
      .init(
        id: "select", title: "Select books", supporting: "To remove them or move them up",
        icon: .Checklist
      ) { onSelect() })
  }
  if let list, list.showsDownloadSwitch, let line = keepDownloadedLine, let onSetKeepDownloaded {
    let keeping = list.keepNextDownloaded
    result.append(.init(
      id: "keep", title: "Keep the next \(KeepDownloadedCount) downloaded",
      supporting: "\(keeping ? "On" : "Off") · \(line)", icon: keeping ? .Check : .Download
    ) { onSetKeepDownloaded(!keeping) })
  }
  if let list, list.isEditable && list.kind != .WantToRead {
    result.append(.init(id: "rename", title: "Rename", icon: .Edit, action: onRename))
  }
  result.append(
    .init(
      id: "pin", title: preference.isPinned ? "Unpin" : "Pin to the top",
      icon: preference.isPinned ? .KeepOff : .Keep
    ) { onPin(!preference.isPinned) })
  result.append(
    .init(
      id: "hide", title: preference.hidden ? "Show again" : "Hide from Lists",
      icon: .VisibilityOff
    ) { onHide(!preference.hidden) })
  if let list, list.isEditable && list.canDeleteInEditor {
    result.append(
      .init(
        id: "delete", title: "Delete list", supporting: "Its books stay in your library",
        icon: .Delete, destructive: true
      ) { onDelete() })
  }
  return result
}
