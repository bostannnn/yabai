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
            item.nativeMenuButton
          }
        }
      }
    } label: { AppIcon(icon).frame(width: AppLayout.iconButtonSize, height: AppLayout.iconButtonSize) }
      .accessibilityLabel(label)
  }
}


@MainActor extension AppContextAction {
  private var menuTitle: some View {
    VStack(alignment: .leading) {
      Text(title)
      if let supporting { Text(supporting) }
    }
  }

  var menuImage: Image? { icon?.templateImage() }

  var nativeMenuButton: some View {
    Button(role: destructive ? .destructive : nil, action: action) {
      if let menuImage {
        Label { menuTitle } icon: { menuImage }
      } else {
        menuTitle
      }
    }.disabled(!enabled)
  }
}
