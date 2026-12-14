import CoreModel
import SwiftUI
import YabaiUI

extension SourceType {
  public func navigationIcon() -> AppIcons {
    switch self {
    case .KAVITA: .CollectionsBookmark
    case .GRIMMORY: .Cloud
    case .LOCAL: .Folder
    }
  }
}
public struct SourceNavigationMenuItem: Equatable, Sendable {
  public let destination: SourceNavigationDestination
  public let label: String
  public let icon: AppIcons
  public let selected: Bool
}
public func sourceNavigationMenuItems(
  sourceOrder: [SourceType], currentSource: SourceType, showAddSource: Bool
) -> [SourceNavigationMenuItem] {
  var items = sourceOrder.map {
    SourceNavigationMenuItem(
      destination: .source(sourceType: $0), label: $0.displayName(), icon: $0.navigationIcon(),
      selected: $0 == currentSource)
  }
  if showAddSource {
    items.append(.init(destination: .addSource, label: "Add a server", icon: .Add, selected: false))
  }
  return items
}
/// The library home (slice 54) places this public button in its leading toolbar slot.
public struct SourceNavigationMenu: View {
  let sourceOrder: [SourceType]
  let currentSource: SourceType
  let showAddSource: Bool
  let onDestinationSelected: (SourceNavigationDestination) -> Void
  @State private var expanded = false
  @Environment(\.loopColors) private var colors
  public init(
    sourceOrder: [SourceType], currentSource: SourceType, showAddSource: Bool = false,
    onDestinationSelected: @escaping (SourceNavigationDestination) -> Void
  ) {
    self.sourceOrder = sourceOrder
    self.currentSource = currentSource
    self.showAddSource = showAddSource
    self.onDestinationSelected = onDestinationSelected
  }
  public var body: some View {
    AppMenu(expanded: $expanded) {
      AppButton(kind: .text, horizontalPadding: .zero, action: { expanded.toggle() }) {
        HStack(spacing: AppLayout.headingGap) {
          Text(currentSource.displayName()).appTextStyle(LoopType.section)
            .foregroundStyle(colors.onBackground).lineLimit(1).fixedSize(horizontal: true, vertical: false)
          AppIcon(.KeyboardArrowDown, size: AppLayout.smallIcon).foregroundStyle(colors.action)
        }
      }.accessibilityLabel(currentSource.displayName())
        .accessibilityHint("Choose a library source")
    } content: {
      ForEach(
        Array(
          sourceNavigationMenuItems(
            sourceOrder: sourceOrder, currentSource: currentSource, showAddSource: showAddSource
          ).enumerated()), id: \.offset
      ) { _, item in
        AppMenuItem(item.label, leadingIcon: item.icon, trailingIcon: item.selected ? .Check : nil)
        {
          expanded = false
          onDestinationSelected(item.destination)
        }.accessibilityAddTraits(item.selected ? .isSelected : [])
      }
    }
  }
}
