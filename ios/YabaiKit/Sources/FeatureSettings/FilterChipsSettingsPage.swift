import CoreModel
import SwiftUI
import YabaiUI

@MainActor @Observable final class FilterChipsOwner {
  typealias Panels = [SourceType: [LibraryFilterPanel]]
  private(set) var source = SourceType.allCases.first ?? .KAVITA
  private(set) var order: [LibraryFilterPanel] = []
  private var received: [LibraryFilterPanel] = []
  private(set) var reorder = AppReorderState { _, _ in }
  @ObservationIgnored var changed: (SourceType, [LibraryFilterPanel]) -> Void

  init(panels: Panels? = nil, changed: @escaping (SourceType, [LibraryFilterPanel]) -> Void) {
    self.changed = changed
    if let panels { select(source, panels: panels) }
  }

  static func tabs(_ sourceOrder: [SourceType]) -> [SourceType] {
    SourceType.allCases.inRailOrder(sourceOrder)
  }
  var defaults: [LibraryFilterPanel] { defaultVisibleLibraryFilterPanels(source) }
  private(set) var hidden: [LibraryFilterPanel] = []
  var canReset: Bool { received != defaults }
  var intro: String {
    "The order of the \(source.displayName()) filter sheet, top to bottom. Drag or use the menu to reorder. Switch a filter off to hide it."
  }
  func select(_ next: SourceType, panels: Panels) {
    guard source != next || order.isEmpty else { return }
    source = next
    received = []
    receive(panels)
    reorder.onDragEnd()
    reorder = AppReorderState { [weak self] from, to in
      guard let self, self.source == next else { return }
      self.move(from, to)
    }
  }
  func receive(_ panels: Panels) {
    let visible = resolveLibraryFilterPanels(sourceType: source, preferredPanels: panels[source])
    guard visible != received else { return }
    // A drag only permutes visible rows. Only a source or membership change affects hidden rows.
    if received.count != visible.count || !visible.allSatisfy(received.contains) {
      hidden = availableLibraryFilterPanels(source).filter { !visible.contains($0) }
    }
    received = visible
    order = visible
  }
  func moves(for panel: LibraryFilterPanel) -> [AppContextAction] {
    guard let index = order.firstIndex(of: panel) else { return [] }
    let origin = source
    return [-1, 1].compactMap { delta in
      guard order.indices.contains(index + delta) else { return nil }
      return AppContextAction(id: String(delta), title: delta < 0 ? "Move up" : "Move down") {
        guard self.source == origin, let current = self.order.firstIndex(of: panel) else { return }
        self.move(current, current + delta)
      }
    }
  }
  func move(_ from: Int, _ to: Int) {
    guard from != to, order.indices.contains(from), order.indices.contains(to) else { return }
    order = order.movedItem(fromIndex: from, toIndex: to)
    changed(source, order)
  }
  func toggle(_ panel: LibraryFilterPanel) {
    if order.contains(panel) {
      guard order.count > 1 else { return }
      changed(source, order.filter { $0 != panel })
    } else if hidden.contains(panel) {
      changed(source, order + [panel])
    }
  }
  func reset() { changed(source, defaults) }
}

@MainActor private struct FilterChipsInput: @MainActor DynamicProperty {
  let panels: FilterChipsOwner.Panels
  let onChange: (SourceType, [LibraryFilterPanel]) -> Void
  @State var owner: FilterChipsOwner

  func update() {
    // Bind even on callback-only updates. Resolve the initial list on the retained owner.
    owner.changed = onChange
    if owner.order.isEmpty { owner.select(owner.source, panels: panels) }
  }
}

struct FilterChipsSettingsPage: View {
  private let tabs: [SourceType]
  private var input: FilterChipsInput
  private var owner: FilterChipsOwner { input.owner }
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  init(
    sourceOrder: [SourceType], panels: FilterChipsOwner.Panels,
    onChange: @escaping (SourceType, [LibraryFilterPanel]) -> Void
  ) {
    tabs = FilterChipsOwner.tabs(sourceOrder)
    input = FilterChipsInput(
      panels: panels, onChange: onChange, owner: FilterChipsOwner(changed: onChange))
  }

  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: AppLayout.smallGap) {
        ForEach(tabs, id: \.self) { source in
          AppTabPill(source.displayName(), selected: source == owner.source) {
            owner.select(source, panels: input.panels)
          }
        }
      }
    }
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      HStack(spacing: AppLayout.controlInset) {
        SettingsPageLine(owner.intro).frame(maxWidth: .infinity, alignment: .leading)
        if owner.canReset { AppTextButton("Reset", action: owner.reset).fixedSize() }
      }.frame(minHeight: AppLayout.buttonHeight)
      AppSettingsGroup {
        VStack(spacing: Self.noGap) {
          ForEach(Array(owner.order.enumerated()), id: \.element) { index, panel in
            VStack(spacing: Self.noGap) {
              if index > 0 { AppSettingsRowDivider() }
              row(panel, index: index)
            }.appReorderableItem(state: owner.reorder, index: index)
          }
          ForEach(owner.hidden, id: \.self) { panel in
            AppSettingsRowDivider()
            row(panel, index: nil)
          }
        }.appReorderContainer(state: owner.reorder)
          .animation(reduceMotion ? nil : AppMotion.spatial, value: owner.order)
      }.id(owner.source)
    }.onChange(of: input.panels) { _, value in
      owner.receive(value)
    }
  }

  private static let noGap: CGFloat = 0
  private static let hiddenAlpha = 0.55
  private func row(_ panel: LibraryFilterPanel, index: Int?) -> some View {
    AppSettingsRow(
      panel.label,
      trailing: {
        if index != nil && owner.order.count > 1 {
          AppNativeMenu("Move \(panel.label)", sections: [
            .init(id: "order", title: "", actions: owner.moves(for: panel))
          ])
        }
        AppSwitch(
          checked: index != nil, label: "Show \(panel.label)",
          enabled: index == nil || owner.order.count > 1
        ) { _ in owner.toggle(panel) }
      },
      leading: {
        if let index {
          AppReorderHandleIcon(state: owner.reorder, index: index, label: panel.label, count: owner.order.count)
        } else {
          Spacer().frame(
            width: AppSettingsDefaults.iconSize + AppSettingsDefaults.handleOverhang * 2)
        }
      }
    ).opacity(index == nil ? Self.hiddenAlpha : 1)
  }
}
