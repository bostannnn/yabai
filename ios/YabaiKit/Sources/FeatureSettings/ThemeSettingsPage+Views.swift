import SwiftUI
import YabaiUI

struct ThemeTileGroup {
  struct Tile {
    let mode: ThemeMode
    let selected: Bool
    let followsDevice: Bool
    let preview: AppTheme

    var partOfDay: String? { followsDevice ? (mode == .paper ? "by day" : "by night") : nil }
    var ringWidth: CGFloat { selected || followsDevice ? 2 : 1 }
    var value: String {
      guard followsDevice else { return "" }
      if selected { return "In use now" }
      return mode == .paper ? "Used by day" : "Used at night"
    }
  }
  let label: String
  let tiles: [Tile]

  static func groups(selected: ThemeMode, systemIsDark: Bool) -> [Self] {
    let options = ThemeMode.settingsEntries + (selected.isAvailableInSettings ? [] : [selected])
    let current: ThemeMode = selected.followsDevice ? (systemIsDark ? .graphite : .paper) : selected
    return themeTileGroups(options).map { label, modes in
      Self(
        label: label,
        tiles: modes.map {
          Tile(mode: $0, selected: $0 == current,
               followsDevice: selected.followsDevice && ($0 == .paper || $0 == .graphite),
               preview: $0.appTheme(systemIsDark: systemIsDark))
        })
    }
  }
}

@MainActor final class ThemeTilesOwner {
  private var selection: ThemeMode?
  private var dark: Bool?
  private(set) var groups: [ThemeTileGroup] = []

  func receive(_ mode: ThemeMode, systemIsDark: Bool) {
    guard mode != selection || dark != systemIsDark else { return }
    selection = mode
    dark = systemIsDark
    groups = ThemeTileGroup.groups(selected: mode, systemIsDark: systemIsDark)
  }
}

@MainActor private struct ThemeTiles: @MainActor DynamicProperty {
  let mode: ThemeMode
  @Environment(\.colorScheme) private var appearance
  @Environment(\.systemAppearanceIsDark) private var systemIsDark
  @State private var owner = ThemeTilesOwner()

  func update() {
    owner.receive(mode, systemIsDark: systemIsDark ?? (appearance == .dark))
  }

  var groups: [ThemeTileGroup] { owner.groups }
}

struct ThemeSettingsPage: View {
  private var tiles: ThemeTiles
  let onSelected: (ThemeMode) -> Void

  init(mode: ThemeMode, onSelected: @escaping (ThemeMode) -> Void) {
    tiles = ThemeTiles(mode: mode)
    self.onSelected = onSelected
  }

  @Environment(\.loopColors) private var colors
  @Environment(\.appTheme) private var theme
  @Environment(\.dynamicTypeSize) private var textSize
  private var columns: [GridItem] {
    Array(repeating: GridItem(.flexible(), spacing: AppLayout.controlInset), count: textSize > .large ? 1 : 2)
  }

  var body: some View {
    HStack {
      VStack(alignment: .leading, spacing: AppLayout.smallGap) {
        Text("Follow device appearance").loopText(LoopType.action)
        Text("Paper by day, Graphite by night").loopText(LoopType.caption).foregroundStyle(colors.muted)
      }.accessibilityHidden(true)
      Spacer()
      AppSwitch(checked: tiles.mode.followsDevice, label: "Follow device appearance. Paper by day, Graphite by night") { follow in
        onSelected(follow ? .system : theme.isDark ? .graphite : .paper)
      }
    }
    AppDivider()
    ForEach(tiles.groups.filter { $0.tiles.first?.mode.followsDevice == false }, id: \.label) { group in
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        AppSectionHeading(group.label)
        LazyVGrid(columns: columns, spacing: AppLayout.controlInset) {
          ForEach(group.tiles, id: \.mode) { tile in
            ThemeTile(tile: tile) { onSelected(tile.mode) }
          }
        }
      }
    }
  }
}

private struct ThemeTile: View {
  let tile: ThemeTileGroup.Tile
  let select: () -> Void
  @Environment(\.loopColors) private var colors

  var body: some View {
    AppCoverButton(tile.mode.label, action: select) {
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        ThemeSpecimen()
          .environment(\.appTheme, tile.preview)
          .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl)
              .strokeBorder(tile.selected ? colors.action : tile.followsDevice ? colors.edge : colors.hair, lineWidth: tile.ringWidth)
          }
        HStack(spacing: AppLayout.headingGap) {
          Text(tile.mode.label).loopText(LoopType.caption).foregroundStyle(colors.onBackground)
          if let caption = tile.partOfDay { Text(caption).loopText(LoopType.caption).foregroundStyle(colors.muted) }
          if tile.selected { AppIcon(.Check, size: AppLayout.smallIcon).foregroundStyle(colors.action) }
        }
      }
    }.accessibilityAddTraits(tile.selected ? .isSelected : [])
      .accessibilityValue(tile.value)
      .accessibilityHint(tile.mode.description)
  }
}

private struct ThemeSpecimen: View {
  @Environment(\.loopColors) private var colors
  var body: some View {
    HStack {
      Text("Aa").loopText(LoopType.title.adjusted(size: 32, lineHeight: 36, weight: 740))
        .foregroundStyle(colors.action)
      Spacer()
      ThemeDot()
    }
    .padding(.horizontal, AppLayout.inset).frame(minHeight: 72)
    .background(colors.background, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl))
  }
}

struct ThemeDot: View {
  @Environment(\.loopColors) private var colors
  var body: some View {
    Circle().fill(colors.action).frame(width: 13, height: 13).padding(AppLayout.headingGap)
      .overlay { Circle().stroke(colors.hair) }.accessibilityHidden(true)
  }
}
