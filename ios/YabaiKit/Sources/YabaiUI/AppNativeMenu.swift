import SwiftUI

/// Choice-only menus use the native menu; controls such as sliders belong in a sheet.
public struct AppNativeMenuSection: Identifiable {
  public let id: String
  public let title: String
  public let actions: [AppContextAction]
  public init(id: String, title: String, actions: [AppContextAction]) {
    self.id = id; self.title = title; self.actions = actions
  }
}
public struct AppNativeMenu: View {
  let label: String
  let sections: [AppNativeMenuSection]
  public init(_ label: String, sections: [AppNativeMenuSection]) { self.label = label; self.sections = sections }
  public var body: some View {
    Menu {
      ForEach(sections) { section in
        Section(section.title) {
          ForEach(section.actions) { item in
            Button(role: item.destructive ? .destructive : nil, action: item.action) {
              HStack { Text(item.title); if let icon = item.icon { AppIcon(icon) } }
            }.disabled(!item.enabled)
          }
        }
      }
    } label: { AppIcon(.MoreHoriz).frame(width: AppLayout.iconButtonSize, height: AppLayout.iconButtonSize) }
      .accessibilityLabel(label)
  }
}
