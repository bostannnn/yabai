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
/// Compute only when presenting the source list or a server's settings.
public struct SourceBookPreview {
  public let count: Int
  public let sample: [ReadableItem]
  public var label: String { count == 1 ? "1 book" : "\(count) books" }

  public init(source: SourceType, items: [ReadableItem]) {
    let matching = items.lazy.filter { $0.sourceType == source }
    count = matching.count
    sample = Array(matching.prefix(5))
  }
}

/// Compact Library source selector. The tablet rail has its own source controls.
public struct SourceNavigationMenu: View {
  let sourceOrder: [SourceType]
  let currentSource: SourceType
  let allowsCompression: Bool
  let showAddSource: Bool
  let items: [ReadableItem]
  let cover: (@MainActor (ReadableItem) -> AnyView)?
  let onOrder: (() -> Void)?
  @State private var pending: (() -> Void)?
  let onDestinationSelected: (SourceNavigationDestination) -> Void
  @State private var expanded = false
  @Environment(\.appContentColor) private var ink
  public init(
    sourceOrder: [SourceType], currentSource: SourceType, showAddSource: Bool = false, allowsCompression: Bool = false,
    items: [ReadableItem] = [], cover: (@MainActor (ReadableItem) -> AnyView)? = nil,
    onOrder: (() -> Void)? = nil,
    onDestinationSelected: @escaping (SourceNavigationDestination) -> Void
  ) {
    self.sourceOrder = sourceOrder
    self.currentSource = currentSource
    self.allowsCompression = allowsCompression
    self.showAddSource = showAddSource
    self.items = items
    self.cover = cover
    self.onOrder = onOrder
    self.onDestinationSelected = onDestinationSelected
  }
  public var body: some View {
    AppButton(kind: .text, horizontalPadding: .zero, action: { expanded = true }) {
      HStack(spacing: AppLayout.headingGap) {
        Text(currentSource.displayName()).modifier(LoopReadingTitle(source: true))
          .foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.8)
          .fixedSize(horizontal: !allowsCompression, vertical: false)
        AppIcon(.KeyboardArrowDown, size: AppLayout.smallIcon).foregroundStyle(ink)
      }
    }.accessibilityLabel(currentSource.displayName())
      .accessibilityHint("Choose a library source")
      .modifier(AppSideSheet(isPresented: $expanded, title: "Library", height: .content, onDismiss: {
        let action = pending
        pending = nil
        action?()
      }, loop: true) {
        VStack(spacing: .zero) {
          ForEach(sourceOrder, id: \.self) { source in
            sourceRow(source)
          }
          if showAddSource || onOrder != nil { AppSheetDivider() }
          if showAddSource {
            AppSettingsRow("Add a server", icon: .Add, onClick: {
              choose { onDestinationSelected(.addSource) }
            })
          }
          if let onOrder {
            AppSettingsRow("Source order", icon: .SwapVert, onClick: { choose(onOrder) })
          }
        }
      })
  }

  private func choose(_ action: @escaping () -> Void) {
    pending = action
    expanded = false
  }

  private func sourceRow(_ source: SourceType) -> some View {
    let preview = SourceBookPreview(source: source, items: items)
    let sample = preview.sample.prefix(3)
    return LoopMembershipRow(
      source.displayName(), supporting: preview.label,
      checked: source == currentSource,
      leading: {
        HStack(spacing: -AppLayout.inset) {
          if let cover, !sample.isEmpty {
            ForEach(sample, id: \.id) { item in
              cover(item).frame(width: 34, height: 51)
            }
          } else {
            AppIcon(source.navigationIcon())
          }
        }.frame(width: 64, alignment: .leading)
      }
    ) {
      choose { onDestinationSelected(.source(sourceType: source)) }
    }
  }
}
