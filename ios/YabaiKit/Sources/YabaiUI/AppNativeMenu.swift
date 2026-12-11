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
  let icon: AppIcons
  let sections: [AppNativeMenuSection]
  public init(_ label: String, icon: AppIcons = .MoreHoriz, sections: [AppNativeMenuSection]) { self.label = label; self.icon = icon; self.sections = sections }
  public var body: some View {
    Menu {
      ForEach(sections) { section in
        Section(section.title) {
          ForEach(section.actions) { item in
            Button(role: item.destructive ? .destructive : nil, action: item.action) {
              HStack { VStack(alignment: .leading) { Text(item.title); if let supporting = item.supporting { Text(supporting) } }; if let icon = item.icon { AppIcon(icon) } }
            }.disabled(!item.enabled)
          }
        }
      }
    } label: { AppIcon(icon).frame(width: AppLayout.iconButtonSize, height: AppLayout.iconButtonSize) }
      .accessibilityLabel(label)
  }
}
