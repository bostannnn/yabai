import SwiftUI
import YabaiUI

struct ThemeTileGroup {
  struct Tile {
    let mode: ThemeMode
    let selected: Bool
    let preview: AppTheme
  }
  let label: String
  let tiles: [Tile]

  static func groups(selected: ThemeMode, systemIsDark: Bool) -> [Self] {
    let options = ThemeMode.settingsEntries + (selected.isAvailableInSettings ? [] : [selected])
    return themeTileGroups(options).map { label, modes in
      Self(
        label: label,
        tiles: modes.map {
          Tile(mode: $0, selected: $0 == selected, preview: $0.appTheme(systemIsDark: systemIsDark))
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

  @Environment(\.dynamicTypeSize) private var textSize
  private var columns: [GridItem] {
    Array(repeating: GridItem(.flexible(), spacing: AppLayout.controlInset), count: textSize > .large ? 1 : 2)
  }

  var body: some View {
    SettingsPageLine(tiles.mode.description)
    ForEach(tiles.groups, id: \.label) { group in
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        AppGroupLabel(group.label)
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
  @Environment(\.appTheme) private var theme
  @Environment(\.dynamicTypeSize) private var textSize
  private static let previewHeight: CGFloat = 96

  var body: some View {
    AppPanel(color: tile.selected ? .surface : .surfaceRaised, onClick: select) {
      VStack(spacing: AppLayout.actionGap) {
        ThemeCovers(theme: tile.preview, size: .tile)
          .padding(.bottom, AppLayout.controlInset)
          .frame(maxWidth: .infinity, alignment: .center)
          .frame(height: Self.previewHeight, alignment: .bottom)
          .background(
            tile.preview.colors.background.color,
            in: RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl))
        HStack(spacing: AppLayout.headingGap) {
          Text(tile.mode.label).appTextStyle(AppMaterialTypography.titleSmall).lineLimit(textSize > .large ? nil : 1)
            .minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading)
          if tile.selected {
            AppIcon(.Check, size: AppLayout.smallIcon).foregroundStyle(theme.colors.primary.color)
          }
        }.padding(.horizontal, AppLayout.smallGap)
      }.padding(AppLayout.actionGap)
    }.overlay {
      RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusContainer)
        .strokeBorder(
          tile.selected
            ? theme.colors.primary.color : theme.colors.outlineVariant.color.opacity(0.5),
          lineWidth: tile.selected ? AppLayout.progressRingWidth : AppLayout.hairline)
    }.accessibilityLabel(tile.mode.label).accessibilityAddTraits(tile.selected ? .isSelected : [])
  }
}

/// A sun over stripes, a glow and a framed title page. The three contexts share the artwork.
struct ThemeCovers: View {
  enum Size {
    case hub, tile, launch
    var width: CGFloat {
      switch self {
      case .hub: 18
      case .tile: 30
      case .launch: 56
      }
    }
    var gap: CGFloat {
      switch self {
      case .hub: 3
      case .tile: AppLayout.countGap
      case .launch: AppLayout.controlInset
      }
    }
  }
  let theme: AppTheme
  let size: Size

  var body: some View {
    Canvas { context, bounds in
      let width = size.width
      let height = bounds.height
      let colors = theme.colors
      let accent = colors.primary.color
      let third = colors.tertiary.color
      let rect = CGRect(x: 0, y: 0, width: width, height: height)
      let cover = Path(roundedRect: rect, cornerRadius: width / 10)
      context.fill(cover, with: .color(colors.surfaceContainerHighest.color))
      let sun = CGRect(
        x: width * 0.2, y: height * 0.42 - width * 0.3, width: width * 0.6, height: width * 0.6)
      context.fill(Path(ellipseIn: sun), with: .color(accent))
      for fraction in [CGFloat(0.66), CGFloat(0.76)] {
        let stripe = CGRect(
          x: width * 0.2, y: height * fraction - width * 0.03,
          width: width * 0.6, height: width * 0.06)
        context.fill(Path(stripe), with: .color(accent))
      }
      context.translateBy(x: width + size.gap, y: 0)
      context.fill(cover, with: .color(accent))
      context.fill(
        cover,
        with: .radialGradient(
          Gradient(colors: [third, third.opacity(0)]),
          center: CGPoint(x: width / 2, y: height * 0.7), startRadius: 0, endRadius: width * 0.8))
      context.translateBy(x: width + size.gap, y: 0)
      context.fill(cover, with: .color(third))
      let frame = Path(rect.insetBy(dx: width * 0.11, dy: width * 0.11))
      context.stroke(
        frame, with: .color(colors.onTertiary.color.opacity(0.6)), lineWidth: width * 0.045)
    }.frame(width: size.width * 3 + size.gap * 2, height: size.width * 1.5)
      .accessibilityHidden(true)
  }
}
